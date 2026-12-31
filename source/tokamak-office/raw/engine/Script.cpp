// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Script.h"
#include "OfficeLibrary.h"

#include <QJsonDocument>
#include <QJSValueIterator>

#include <com/sun/star/animations/XTimeContainer.hpp>
#include <com/sun/star/awt/XCallback.hpp>
#include <com/sun/star/awt/XRequestCallback.hpp>
#include <com/sun/star/beans/PropertyValue.hpp>
#include <com/sun/star/container/XEnumerationAccess.hpp>
#include <com/sun/star/container/XIndexAccess.hpp>
#include <com/sun/star/container/XIndexContainer.hpp>
#include <com/sun/star/container/XNameAccess.hpp>
#include <com/sun/star/frame/XDispatchProvider.hpp>
#include <com/sun/star/frame/XStatusListener.hpp>
#include <com/sun/star/container/XNameContainer.hpp>
#include <com/sun/star/document/XUndoAction.hpp>
#include <com/sun/star/drawing/XDrawPage.hpp>
#include <com/sun/star/drawing/XShape.hpp>
#include <com/sun/star/lang/XMultiComponentFactory.hpp>
#include <com/sun/star/lang/XServiceInfo.hpp>
#include <com/sun/star/lang/XMultiServiceFactory.hpp>
#include <com/sun/star/reflection/InvocationTargetException.hpp>
#include <com/sun/star/ui/test/XUITest.hpp>
#include <com/sun/star/uno/XInterface.hpp>
#include <atomic>
#include <cmath>
#include <cppuhelper/implbase1.hxx>
#include <cppuhelper/queryinterface.hxx>

#include <future>
#include <typelib/typedescription.hxx>
#include <sys/mman.h>
#include <uno/data.h>
#include <unistd.h>

using namespace com::sun::star;
using uno::TypeDescription;

namespace
{
QString fromUno(const rtl::OUString &text) { return QString(reinterpret_cast<const QChar *>(text.getStr()), text.getLength()); }
rtl::OUString toOUString(const QString &text) { return rtl::OUString(reinterpret_cast<const sal_Unicode *>(text.utf16()), sal_Int32(text.size())); }
QString typeName(typelib_TypeDescriptionReference *type) { return fromUno(rtl::OUString(type->pTypeName)); }

// Every member of a struct, those of what it extends first.
template<typename Each> void members(typelib_CompoundTypeDescription *type, Each each)
{
    if (type->pBaseTypeDescription) members(type->pBaseTypeDescription, each);
    for (sal_Int32 i = 0; i < type->nMembers; ++i) each(fromUno(rtl::OUString(type->ppMemberNames[i])), type->ppTypeRefs[i], type->pMemberOffsets[i]);
}

// Hears how a command is, which is said as soon as it asks.
struct Listener : cppu::WeakImplHelper1<frame::XStatusListener> {
    bool enabled = false;
    void SAL_CALL statusChanged(const frame::FeatureStateEvent &event) override { enabled = event.IsEnabled; }
    void SAL_CALL disposing(const lang::EventObject &) override {}
};

// Why the exception being caught was thrown.
QString reason()
{
    try {
        throw;
    } catch (const reflection::InvocationTargetException &wrapper) {
        // What a method threw comes wrapped.
        uno::Exception inner;
        wrapper.TargetException >>= inner;
        return typeName(wrapper.TargetException.getValueTypeRef()).section(QLatin1Char('.'), -1) + QStringLiteral(": ") + fromUno(inner.Message);
    } catch (const uno::Exception &exception) {
        return QStringLiteral("LibreOffice: ") + fromUno(exception.Message);
    }
}

// A step of Undo for what LibreOffice does not undo by itself: calls to its objects. It runs in
// LibreOffice's thread, long after the script that made it, so it has nothing of JavaScript's.
struct Call {
    uno::Reference<script::XInvocation2> object;
    rtl::OUString name;
    uno::Sequence<uno::Any> values;
};
class Step : public cppu::WeakImplHelper1<document::XUndoAction>
{
public:
    Step(const QString &title, std::vector<Call> undo, std::vector<Call> redo)
        : m_title(toOUString(title)), m_undo(std::move(undo)), m_redo(std::move(redo)) {}
    rtl::OUString SAL_CALL getTitle() override { return m_title; }
    void SAL_CALL undo() override { run(m_undo); }
    void SAL_CALL redo() override { run(m_redo); }

private:
    // What moves on a slide. LibreOffice may have given it another root since, so these go in the one it has now.
    static void replaceAnimation(const Call &call)
    {
        const uno::Reference<container::XEnumerationAccess> now(call.object->getValue(call.name), uno::UNO_QUERY);
        const uno::Reference<animations::XTimeContainer> root(now, uno::UNO_QUERY);
        if (!root.is()) return;
        std::vector<uno::Reference<animations::XAnimationNode>> before;
        for (const auto each = now->createEnumeration(); each->hasMoreElements();) before.emplace_back(each->nextElement(), uno::UNO_QUERY);
        for (const auto &node : before) root->removeChild(node);
        for (sal_Int32 i = 0; i < call.values.getLength(); ++i) root->appendChild(uno::Reference<animations::XAnimationNode>(call.values[i], uno::UNO_QUERY));
    }
    // All the custom shows of a presentation, each its name and its slides: one that was removed cannot be put back.
    static void replaceShows(const Call &call)
    {
        const uno::Reference<container::XNameContainer> shows(call.object->getValue(call.name), uno::UNO_QUERY_THROW);
        const uno::Reference<lang::XSingleServiceFactory> factory(shows, uno::UNO_QUERY_THROW);
        for (const rtl::OUString &name : shows->getElementNames()) shows->removeByName(name);
        for (const uno::Any &one : call.values) {
            const auto parts = one.get<uno::Sequence<uno::Any>>();
            const uno::Reference<container::XIndexContainer> show(factory->createInstance(), uno::UNO_QUERY_THROW);
            for (sal_Int32 i = 1; i < parts.getLength(); ++i) show->insertByIndex(i - 1, uno::Any(uno::Reference<drawing::XDrawPage>(parts[i], uno::UNO_QUERY)));
            shows->insertByName(parts[0].get<rtl::OUString>(), uno::Any(show));
        }
    }
    static void run(const std::vector<Call> &calls)
    {
        for (const Call &call : calls) {
            uno::Sequence<sal_Int16> indices;
            uno::Sequence<uno::Any> outs;
            // One of them failing must not keep the others from being done, nor end LibreOffice.
            try {
                if (call.name == "AnimationNode") replaceAnimation(call);
                else if (call.name == "CustomPresentations") replaceShows(call);
                else if (call.object->hasMethod(call.name)) call.object->invoke(call.name, call.values, indices, outs);
                else if (call.values.getLength()) call.object->setValue(call.name, call.values[0]);
            } catch (const uno::Exception &) {
            }
        }
    }
    const rtl::OUString m_title;
    const std::vector<Call> m_undo, m_redo;
};
}

Script::Script(const QByteArray &install)
    : m_install(install)
{
}

template<typename What> auto Script::guarded(What what) -> decltype(what())
{
    try {
        return what();
    } catch (const uno::Exception &) {
        m_engine.throwError(QJSValue::GenericError, reason());
    }
    return decltype(what())();
}

namespace
{
// Something LibreOffice keeps for all of itself, by the name of the function that tells.
template<typename Interface> uno::Reference<Interface> processWide(const QByteArray &install, const char *function)
{
    // Some versions return it, some a reference to it: the address of it comes back either way.
    const auto tell = officeFunction<const uno::Reference<Interface> *(*)(void *room)>(install, "libcomphelper.so", function);
    void *room = nullptr;
    return tell ? *tell(&room) : uno::Reference<Interface>();
}
}

const uno::Reference<uno::XComponentContext> &Script::office(const QByteArray &install)
{
    static const auto found = processWide<uno::XComponentContext>(install, "_ZN10comphelper26getProcessComponentContextEv");
    return found;
}

uno::Reference<uno::XInterface> Script::services(const QByteArray &install)
{
    return processWide<lang::XMultiServiceFactory>(install, "_ZN10comphelper24getProcessServiceFactoryEv");
}

namespace
{
// An object of ours that LibreOffice holds.
template<typename Interface> class Given : public Interface
{
public:
    uno::Any SAL_CALL queryInterface(const uno::Type &type) override { return cppu::queryInterface(type, static_cast<Interface *>(this), static_cast<uno::XInterface *>(this)); }
    void SAL_CALL acquire() noexcept override { ++m_count; }
    void SAL_CALL release() noexcept override { if (!--m_count) delete this; }

protected:
    virtual ~Given() = default;

private:
    std::atomic<int> m_count = 0;
};

class Callback final : public Given<awt::XCallback>
{
public:
    explicit Callback(std::function<void()> what) : m_what(std::move(what)) {}
    void SAL_CALL notify(const uno::Any &) override { m_what(); }

private:
    std::function<void()> m_what;
};

class UndoStep final : public Given<document::XUndoAction>
{
public:
    UndoStep(const QString &title, std::function<void()> undo, std::function<void()> redo) : m_title(toOUString(title)), m_undo(std::move(undo)), m_redo(std::move(redo)) {}
    rtl::OUString SAL_CALL getTitle() override { return m_title; }
    void SAL_CALL undo() override { m_undo(); }
    void SAL_CALL redo() override { m_redo(); }

private:
    const rtl::OUString m_title;
    std::function<void()> m_undo, m_redo;
};
}

bool Script::within(const QByteArray &install, const std::function<void()> &what)
{
    const auto &context = office(install);
    if (!context.is()) return false;
    static const uno::Reference<awt::XRequestCallback> thread(context->getServiceManager()->createInstanceWithContext(rtl::OUString("com.sun.star.awt.AsyncCallback"), context), uno::UNO_QUERY);
    if (!thread.is()) return false;
    std::promise<void> done;
    thread->addCallback(new Callback([&] { what(); done.set_value(); }), uno::Any());
    done.get_future().wait();
    return true;
}

namespace
{
std::atomic<int> keptWidth = 0;
// In twips, without the grey around it.
int browseWidth() { return keptWidth * 15 - 810; }
}

bool Script::pageless() { return keptWidth > 0; }

// LibreOffice makes the lines as wide as what it shows, and while it paints a tile it shows only that: the text would be
// laid out narrow for every tile, wide again after, and all painted anew without end. So while there are no pages its
// function that says how wide (SwViewShell::GetBrowseWidth) goes on in ours. Only on x86, whose jump this is, and only
// if it begins as the one this was written for.
void Script::keepWidth(int width)
{
#ifdef __x86_64__
    constexpr size_t size = 16;
    static uchar was[size];
    static uchar *there = nullptr;
    const auto write = [](const uchar *code) {
        const quintptr page = quintptr(sysconf(_SC_PAGESIZE)), start = quintptr(there) & ~(page - 1);
        const size_t length = quintptr(there) + size - start;
        if (mprotect(reinterpret_cast<void *>(start), length, PROT_READ | PROT_WRITE | PROT_EXEC)) return false;
        memcpy(there, code, size);
        mprotect(reinterpret_cast<void *>(start), length, PROT_READ | PROT_EXEC);
        return true;
    };
    if ((width > 0) != pageless()) {
        if (width > 0) {
            there = officeFunction<uchar *>(m_install, "libswlo.so", "_ZNK11SwViewShell14GetBrowseWidthEv");
            // endbr64; push %rbp; lea …(%rip), %rdx; mov %rsp, %rbp; push %r14
            constexpr uchar first[] = {0xf3, 0x0f, 0x1e, 0xfa, 0x55, 0x48, 0x8d, 0x15}, then[] = {0x48, 0x89, 0xe5, 0x41};
            if (!there || memcmp(there, first, sizeof first) || memcmp(there + 12, then, sizeof then)) return;
            memcpy(was, there, size);
            // endbr64; movabs $ours, %rax; jmp *%rax
            uchar jump[size] = {0xf3, 0x0f, 0x1e, 0xfa, 0x48, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xe0};
            int (*const ours)() = browseWidth;
            memcpy(jump + 6, &ours, sizeof ours);
            keptWidth = width;
            if (!write(jump)) keptWidth = 0;
            return;
        }
        if (!write(was)) return;
    }
    keptWidth = std::max(0, width);
#else
    Q_UNUSED(width)
#endif
}

bool Script::press(const QByteArray &install, const QString &name)
{
    const auto &context = office(install);
    if (!context.is()) return false;
    try {
        const uno::Reference<ui::test::XUITest> hands(context->getServiceManager()->createInstanceWithContext(rtl::OUString("org.libreoffice.uitest.UITest"), context), uno::UNO_QUERY);
        const auto dialog = hands.is() ? hands->getTopFocusWindow() : nullptr;
        const auto button = dialog.is() ? dialog->getChild(toOUString(name)) : nullptr;
        if (!button.is()) return false;
        button->executeAction(rtl::OUString("CLICK"), {});
        return true;
    } catch (const uno::Exception &) {
        return false;
    }
}

bool Script::prepare()
{
    if (m_context.is()) return true;
    m_context = office(m_install);
    if (!m_context.is()) return false;
    const auto services = m_context->getServiceManager();
    m_converter.set(services->createInstanceWithContext(rtl::OUString("com.sun.star.script.Converter"), m_context), uno::UNO_QUERY);
    m_invocation.set(services->createInstanceWithContext(rtl::OUString("com.sun.star.script.Invocation"), m_context), uno::UNO_QUERY);

    m_engine.installExtensions(QJSEngine::ConsoleExtension);
    QJSEngine::setObjectOwnership(this, QJSEngine::CppOwnership);
    m_engine.globalObject().setProperty(QStringLiteral("bridge"), m_engine.newQObject(this));
    const QJSValue prelude = m_engine.importModule(QStringLiteral(":/scripts/uno.mjs"));
    if (prelude.isError()) qWarning("%s", qPrintable(prelude.toString()));
    m_wrap = prelude.property(QStringLiteral("wrap"));
    return m_wrap.isCallable();
}

QByteArray Script::call(const QString &name, const QByteArray &arguments, QString *error)
{
    m_leftStep = false;
    const auto fail = [&](const QJSValue &why) {
        *error = QStringLiteral("%1: %2").arg(name, why.toString());
        const QString where = why.property(QStringLiteral("stack")).toString();
        if (why.isError()) *error += QStringLiteral(" (%1)").arg(where.section(QLatin1Char('\n'), 0, 1).replace(QLatin1Char('\n'), QLatin1String(" ← ")));
        m_engine.catchError();
        return QByteArray();
    };
    try {
        if (!prepare()) return fail(QJSValue(QStringLiteral("LibreOffice's objects are out of reach")));
    } catch (const uno::Exception &) {
        return fail(QJSValue(reason()));
    }
    const QJSValue module = m_engine.importModule(QStringLiteral(":/scripts/%1.mjs").arg(name.section(QLatin1Char('.'), 0, 0)));
    if (module.isError()) return fail(module);
    const QJSValue function = module.property(name.section(QLatin1Char('.'), 1));
    if (!function.isCallable()) return fail(QJSValue(QStringLiteral("no such function")));
    const QJSValue json = m_engine.globalObject().property(QStringLiteral("JSON"));
    const QJSValue given = json.property(QStringLiteral("parse")).call({QString::fromUtf8(arguments.isEmpty() ? QByteArrayLiteral("{}") : arguments)});
    m_running = true;
    const QJSValue answer = function.call({given});
    const QJSValue text = answer.isError() ? answer : json.property(QStringLiteral("stringify")).call({answer});
    m_running = false;
    forget();
    if (text.isError()) return fail(text);
    return text.isUndefined() ? QByteArrayLiteral("null") : text.toString().toUtf8();
}

void Script::forget()
{
    m_objects.removeIf([this](const auto &object) { return !m_held.contains(object.key()); });
    m_invocations.clear();
}

QJSValue Script::step(const QString &title, const QJSValue &undo, const QJSValue &redo)
{
    // Undo runs in the thread scripts do, and maybe while one does.
    const auto run = [this](const QJSValue &what) {
        const QJSValue answer = what.call();
        if (answer.isError()) qWarning("%s", qPrintable(answer.toString()));
        m_engine.catchError();
        if (!m_running) forget();
    };
    return keep(Any(uno::Reference<document::XUndoAction>(new UndoStep(title, [=] { run(undo); }, [=] { run(redo); }))));
}

QJSValue Script::context()
{
    return keep(uno::Any(m_context));
}

QJSValue Script::keep(const Any &any)
{
    uno::Reference<uno::XInterface> object;
    any >>= object;
    if (!object.is()) return QJSValue(QJSValue::NullValue);
    const int id = m_next++;
    m_objects.insert(id, any);
    return m_wrap.call({id});
}

Script::Object Script::at(int object)
{
    auto found = m_invocations.find(object);
    if (found == m_invocations.end()) {
        Object made;
        const auto known = m_objects.constFind(object);
        if (known != m_objects.constEnd()) made.set(m_invocation->createInstanceWithArguments(uno::Sequence<Any>(&*known, 1)), uno::UNO_QUERY);
        found = m_invocations.insert(object, made);
    }
    if (!found->is()) throw uno::RuntimeException(rtl::OUString("an object of a script that has ended"));
    return *found;
}

QJSValue Script::get(int object, const QString &name)
{
    return guarded([&]() -> QJSValue {
        const Object held = at(object);
        bool number = false;
        const int index = name.toInt(&number);
        if (number) {
            const uno::Reference<container::XIndexAccess> list(m_objects.value(object), uno::UNO_QUERY);
            if (!list.is() || index < 0 || index >= list->getCount()) return {};
            return toScript(list->getByIndex(index));
        }
        const rtl::OUString wanted = toOUString(name);
        if (held->hasProperty(wanted)) return toScript(held->getValue(wanted));
        const uno::Reference<container::XNameAccess> names(m_objects.value(object), uno::UNO_QUERY);
        if (names.is() && names->hasByName(wanted)) return toScript(names->getByName(wanted));
        return {};
    });
}

void Script::set(int object, const QString &name, const QJSValue &value)
{
    guarded([&] { at(object)->setValue(toOUString(name), toUno(value)); return 0; });
}

QJSValue Script::invoke(int object, const QString &name, const QJSValue &arguments)
{
    m_leftStep = m_leftStep || name == QLatin1String("leaveUndoContext");
    return guarded([&]() -> QJSValue {
        const int count = arguments.property(QStringLiteral("length")).toInt();
        uno::Sequence<uno::Any> given(count);
        for (int i = 0; i < count; ++i) given.getArray()[i] = toUno(arguments.property(quint32(i)));
        uno::Sequence<sal_Int16> outIndices;
        uno::Sequence<uno::Any> outs;
        const uno::Any answer = at(object)->invoke(toOUString(name), given, outIndices, outs);
        // What it gives back through its arguments, when it gives nothing else.
        if (!answer.hasValue() && outs.getLength()) return toScript(outs[0]);
        return toScript(answer);
    });
}

bool Script::has(int object, const QString &name)
{
    return guarded([&] {
        const uno::Reference<container::XNameAccess> names(m_objects.value(object), uno::UNO_QUERY);
        const rtl::OUString wanted = toOUString(name);
        return at(object)->hasProperty(wanted) || at(object)->hasMethod(wanted) || (names.is() && names->hasByName(wanted));
    });
}

bool Script::isMethod(int object, const QString &name)
{
    return guarded([&] { return bool(at(object)->hasMethod(toOUString(name))); });
}

QJSValue Script::list(int object)
{
    return guarded([&] {
        QJSValue array = m_engine.newArray();
        quint32 count = 0;
        const uno::Reference<container::XIndexAccess> indexed(m_objects.value(object), uno::UNO_QUERY);
        const uno::Reference<container::XEnumerationAccess> enumerated(m_objects.value(object), uno::UNO_QUERY);
        if (indexed.is()) {
            for (sal_Int32 i = 0; i < indexed->getCount(); ++i) array.setProperty(count++, toScript(indexed->getByIndex(i)));
        } else if (enumerated.is()) {
            const uno::Reference<container::XEnumeration> all = enumerated->createEnumeration();
            while (all.is() && all->hasMoreElements()) array.setProperty(count++, toScript(all->nextElement()));
        } else {
            const uno::Reference<container::XEnumeration> all(m_objects.value(object), uno::UNO_QUERY);
            while (all.is() && all->hasMoreElements()) array.setProperty(count++, toScript(all->nextElement()));
        }
        return array;
    });
}

bool Script::supports(int object, const QString &service)
{
    return guarded([&] {
        const uno::Reference<lang::XServiceInfo> info(m_objects.value(object), uno::UNO_QUERY);
        return info.is() && info->supportsService(toOUString(service));
    });
}

QString Script::stateOf(int frame, const QString &command)
{
    return guarded([&] {
        const uno::Reference<frame::XDispatchProvider> provider(m_objects.value(frame), uno::UNO_QUERY_THROW);
        util::URL url;
        url.Complete = toOUString(command);
        url.Main = toOUString(command.section(QLatin1Char('?'), 0, 0));
        url.Protocol = toOUString(QStringLiteral(".uno:"));
        url.Path = toOUString(command.section(QLatin1Char('?'), 0, 0).mid(5));
        url.Arguments = toOUString(command.section(QLatin1Char('?'), 1));
        const uno::Reference<frame::XDispatch> dispatch = provider->queryDispatch(url, {}, 0);
        if (!dispatch.is()) return QStringLiteral("unknown");
        Listener *heard = new Listener;
        const uno::Reference<frame::XStatusListener> listener(heard);
        dispatch->addStatusListener(listener, url);
        dispatch->removeStatusListener(listener, url);
        return heard->enabled ? QStringLiteral("enabled") : QStringLiteral("disabled");
    });
}

bool Script::same(int one, int other)
{
    uno::Reference<uno::XInterface> first, second;
    m_objects.value(one) >>= first;
    m_objects.value(other) >>= second;
    return first == second;
}

void Script::hold(int object)
{
    m_held.insert(object);
}

void Script::release(int object)
{
    m_held.remove(object);
}

QString Script::hash(int object)
{
    uno::Reference<uno::XInterface> held;
    m_objects.value(object) >>= held;
    return QString::number(reinterpret_cast<quintptr>(held.get()));
}

QString Script::shapeHash(int object)
{
    uno::Reference<drawing::XShape> held;
    m_objects.value(object) >>= held;
    return QString::number(reinterpret_cast<quintptr>(static_cast<uno::XInterface *>(held.get())));
}

void Script::undoStep(int manager, const QString &title, const QJSValue &undo, const QJSValue &redo)
{
    m_leftStep = true;
    guarded([&] {
        const auto calls = [this](const QJSValue &list) {
            std::vector<Call> result;
            const int count = list.property(QStringLiteral("length")).toInt();
            for (int i = 0; i < count; ++i) {
                const QJSValue entry = list.property(quint32(i));
                const QJSValue values = entry.property(2);
                uno::Sequence<uno::Any> given(values.property(QStringLiteral("length")).toInt());
                for (int j = 0; j < given.getLength(); ++j) given.getArray()[j] = toUno(values.property(quint32(j)));
                result.push_back({at(entry.property(0).property(QStringLiteral("__id")).toInt()), toOUString(entry.property(1).toString()), given});
            }
            return result;
        };
        const uno::Reference<document::XUndoAction> step(new Step(title, calls(undo), calls(redo)));
        uno::Sequence<sal_Int16> indices;
        uno::Sequence<uno::Any> outs;
        const uno::Any given(step);
        at(manager)->invoke(rtl::OUString("addUndoAction"), uno::Sequence<uno::Any>(&given, 1), indices, outs);
        return 0;
    });
}

QJSValue Script::make(const QString &type, const QJSValue &members)
{
    return guarded([&] { return toScript(toStruct(type, members)); });
}

QJSValue Script::typed(const QString &type, const QJSValue &value)
{
    QJSValue out = m_engine.newObject();
    out.setProperty(QStringLiteral("__typed"), type);
    out.setProperty(QStringLiteral("value"), value);
    return out;
}

QJSValue Script::toScript(const Any &any)
{
    const void *data = any.getValue();
    switch (any.getValueTypeClass()) {
    case uno::TypeClass_VOID: return QJSValue(QJSValue::NullValue);
    case uno::TypeClass_BOOLEAN: return QJSValue(bool(*static_cast<const sal_Bool *>(data)));
    case uno::TypeClass_CHAR: return QJSValue(QString(QChar(*static_cast<const sal_Unicode *>(data))));
    case uno::TypeClass_BYTE: return QJSValue(int(*static_cast<const sal_Int8 *>(data)));
    case uno::TypeClass_SHORT: return QJSValue(int(*static_cast<const sal_Int16 *>(data)));
    case uno::TypeClass_UNSIGNED_SHORT: return QJSValue(int(*static_cast<const sal_uInt16 *>(data)));
    case uno::TypeClass_LONG: return QJSValue(int(*static_cast<const sal_Int32 *>(data)));
    case uno::TypeClass_UNSIGNED_LONG: return QJSValue(uint(*static_cast<const sal_uInt32 *>(data)));
    case uno::TypeClass_HYPER: return QJSValue(double(*static_cast<const sal_Int64 *>(data)));
    case uno::TypeClass_UNSIGNED_HYPER: return QJSValue(double(*static_cast<const sal_uInt64 *>(data)));
    case uno::TypeClass_FLOAT: return QJSValue(double(*static_cast<const float *>(data)));
    case uno::TypeClass_DOUBLE: return QJSValue(*static_cast<const double *>(data));
    case uno::TypeClass_STRING: return QJSValue(fromUno(*static_cast<const rtl::OUString *>(data)));
    case uno::TypeClass_TYPE: return QJSValue(fromUno(static_cast<const uno::Type *>(data)->getTypeName()));
    case uno::TypeClass_ENUM: {
        // By its name.
        const TypeDescription description(any.getValueTypeRef());
        const auto *type = reinterpret_cast<typelib_EnumTypeDescription *>(description.get());
        const sal_Int32 value = *static_cast<const sal_Int32 *>(data);
        for (sal_Int32 i = 0; i < type->nEnumValues; ++i)
            if (type->pEnumValues[i] == value) return QJSValue(fromUno(rtl::OUString(type->ppEnumNames[i])));
        return QJSValue(int(value));
    }
    case uno::TypeClass_SEQUENCE: {
        const TypeDescription description(any.getValueTypeRef());
        const auto *type = reinterpret_cast<typelib_IndirectTypeDescription *>(description.get());
        const auto *sequence = *static_cast<uno_Sequence *const *>(data);
        if (type->pType->eTypeClass == typelib_TypeClass_BYTE)
            return m_engine.toScriptValue(QByteArray(sequence->elements, sequence->nElements));
        const TypeDescription element(type->pType);
        QJSValue array = m_engine.newArray(uint(sequence->nElements));
        for (sal_Int32 i = 0; i < sequence->nElements; ++i) {
            const char *at = sequence->elements + i * element.get()->nSize;
            array.setProperty(quint32(i), toScript(type->pType->eTypeClass == typelib_TypeClass_ANY ? *reinterpret_cast<const Any *>(at) : Any(at, type->pType)));
        }
        array.setProperty(QStringLiteral("__type"), typeName(any.getValueTypeRef()));
        return array;
    }
    case uno::TypeClass_STRUCT:
    case uno::TypeClass_EXCEPTION: {
        const TypeDescription description(any.getValueTypeRef());
        QJSValue object = m_engine.newObject();
        object.setProperty(QStringLiteral("__type"), typeName(any.getValueTypeRef()));
        members(reinterpret_cast<typelib_CompoundTypeDescription *>(description.get()), [&](const QString &name, typelib_TypeDescriptionReference *type, sal_Int32 offset) {
            const char *at = static_cast<const char *>(data) + offset;
            object.setProperty(name, toScript(type->eTypeClass == typelib_TypeClass_ANY ? *reinterpret_cast<const Any *>(at) : Any(at, type)));
        });
        return object;
    }
    case uno::TypeClass_INTERFACE: return keep(any);
    default: return {};
    }
}

Script::Any Script::toUno(const QJSValue &value)
{
    if (value.isBool()) return Any(value.toBool());
    if (value.isNumber()) {
        const double number = value.toNumber();
        if (std::floor(number) == number && std::abs(number) <= 2147483647.0) return Any(sal_Int32(number));
        return Any(number);
    }
    if (value.isString()) return Any(toOUString(value.toString()));
    if (value.isArray()) {
        const int count = value.property(QStringLiteral("length")).toInt();
        uno::Sequence<Any> list(count);
        bool named = count > 0;
        for (int i = 0; i < count; ++i) {
            list.getArray()[i] = toUno(value.property(quint32(i)));
            named = named && list[i].getValueType() == cppu::UnoType<beans::PropertyValue>::get();
        }
        // What came from LibreOffice goes back as the list it was.
        const TypeDescription was(toOUString(value.property(QStringLiteral("__type")).toString()));
        if (was.is()) return m_converter->convertTo(Any(list), uno::Type(was.get()->pWeakRef));
        if (!named) return Any(list);
        uno::Sequence<beans::PropertyValue> values(count);
        for (int i = 0; i < count; ++i) list[i] >>= values.getArray()[i];
        return Any(values);
    }
    if (value.toVariant().typeId() == QMetaType::QByteArray) {
        const QByteArray bytes = value.toVariant().toByteArray();
        return Any(uno::Sequence<sal_Int8>(reinterpret_cast<const sal_Int8 *>(bytes.constData()), sal_Int32(bytes.size())));
    }
    if (!value.isObject()) return {};
    const QJSValue id = value.property(QStringLiteral("__id"));
    if (id.isNumber()) return m_objects.value(id.toInt());
    const QJSValue typed = value.property(QStringLiteral("__typed"));
    if (typed.isString()) {
        const TypeDescription description(toOUString(typed.toString()));
        if (!description.is()) throw uno::RuntimeException(toOUString(QStringLiteral("no type ") + typed.toString()));
        return m_converter->convertTo(toUno(value.property(QStringLiteral("value"))), uno::Type(description.get()->pWeakRef));
    }
    const QJSValue type = value.property(QStringLiteral("__type"));
    if (type.isString()) return toStruct(type.toString(), value);
    // { Name: value } as LibreOffice's list of properties.
    std::vector<beans::PropertyValue> properties;
    QJSValueIterator each(value);
    while (each.hasNext()) {
        each.next();
        beans::PropertyValue property;
        property.Name = toOUString(each.name());
        property.Value = toUno(each.value());
        properties.push_back(property);
    }
    return Any(uno::Sequence<beans::PropertyValue>(properties.data(), sal_Int32(properties.size())));
}

Script::Any Script::toStruct(const QString &type, const QJSValue &given)
{
    const TypeDescription description(toOUString(type));
    if (!description.is() || (description.get()->eTypeClass != typelib_TypeClass_STRUCT && description.get()->eTypeClass != typelib_TypeClass_EXCEPTION))
        throw uno::RuntimeException(toOUString(QStringLiteral("no struct ") + type));
    std::vector<char> memory(size_t(description.get()->nSize));
    uno_constructData(memory.data(), description.get());
    try {
        members(reinterpret_cast<typelib_CompoundTypeDescription *>(description.get()), [&](const QString &name, typelib_TypeDescriptionReference *member, sal_Int32 offset) {
            const QJSValue value = given.property(name);
            if (value.isUndefined()) return;
            Any converted = toUno(value);
            if (member->eTypeClass == typelib_TypeClass_ANY) {
                *reinterpret_cast<Any *>(memory.data() + offset) = converted;
                return;
            }
            if (!converted.hasValue()) return;
            if (!typelib_typedescriptionreference_equals(converted.getValueTypeRef(), member)) converted = m_converter->convertTo(converted, uno::Type(member));
            uno_type_assignData(memory.data() + offset, member, const_cast<void *>(converted.getValue()), converted.getValueTypeRef(),
                                reinterpret_cast<uno_QueryInterfaceFunc>(uno::cpp_queryInterface), reinterpret_cast<uno_AcquireFunc>(uno::cpp_acquire), reinterpret_cast<uno_ReleaseFunc>(uno::cpp_release));
        });
    } catch (...) {
        uno_destructData(memory.data(), description.get(), reinterpret_cast<uno_ReleaseFunc>(uno::cpp_release));
        throw;
    }
    const Any made(memory.data(), description.get()->pWeakRef);
    uno_destructData(memory.data(), description.get(), reinterpret_cast<uno_ReleaseFunc>(uno::cpp_release));
    return made;
}
