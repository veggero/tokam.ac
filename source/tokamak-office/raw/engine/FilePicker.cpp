// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "FilePicker.h"
#include "OfficeLibrary.h"
#include "Script.h"

#include <QCborArray>
#include <QMap>
#include <QMutex>

#include <com/sun/star/beans/NamedValue.hpp>
#include <com/sun/star/container/XSet.hpp>
#include <com/sun/star/lang/XInitialization.hpp>
#include <com/sun/star/lang/XMultiComponentFactory.hpp>
#include <com/sun/star/lang/XServiceInfo.hpp>
#include <com/sun/star/lang/XSingleComponentFactory.hpp>
#include <com/sun/star/ui/dialogs/ControlActions.hpp>
#include <com/sun/star/ui/dialogs/ExecutableDialogResults.hpp>
#include <com/sun/star/ui/dialogs/ExtendedFilePickerElementIds.hpp>
#include <com/sun/star/ui/dialogs/TemplateDescription.hpp>
#include <com/sun/star/ui/dialogs/XAsynchronousExecutableDialog.hpp>
#include <com/sun/star/ui/dialogs/XFilePicker3.hpp>
#include <com/sun/star/ui/dialogs/XFilePickerControlAccess.hpp>
#include <com/sun/star/ui/dialogs/XFolderPicker2.hpp>
#include <cppuhelper/implbase2.hxx>
#include <cppuhelper/implbase3.hxx>
#include <cppuhelper/implbase5.hxx>


using namespace com::sun::star;
using namespace com::sun::star::ui::dialogs;
using rtl::OUString;

namespace
{
QString text(const OUString &from) { return QString(reinterpret_cast<const QChar *>(from.getStr()), from.getLength()); }
OUString office(const QString &from) { return OUString(reinterpret_cast<const sal_Unicode *>(from.utf16()), sal_Int32(from.size())); }

std::function<void(const QCborMap &)> s_ask;
QByteArray s_office;

// One question to the window, answered in LibreOffice's own thread.
class Question
{
public:
    virtual ~Question() = default;
    void take(const QStringList &urls, int filter)
    {
        m_urls = urls;
        if (filter >= 0) m_filter = filter;
        m_answered = true;
        if (const uno::Reference<XDialogClosedListener> listener = std::exchange(m_listener, {}); listener.is()) {
            DialogClosedEvent event;
            event.DialogResult = result();
            listener->dialogClosed(event);
        }
    }

    static QMutex s_lock;
    // Those waiting, held so that they are still there when the answer comes.
    static QMap<int, std::pair<uno::Reference<uno::XInterface>, Question *>> s_open;

protected:
    void ask(QCborMap what, const uno::Reference<uno::XInterface> &self)
    {
        m_answered = false;
        static int last = 0;
        {
            QMutexLocker lock(&s_lock);
            s_open.insert(++last, {self, this});
            what[QLatin1String("id")] = last;
        }
        what[QLatin1String("title")] = m_title;
        what[QLatin1String("start")] = m_start;
        s_ask(what);
    }
    // As LibreOffice's own dialogs wait for their end.
    sal_Int16 wait()
    {
        static const auto yield = officeFunction<void (*)()>(s_office, "libvcllo.so", "_ZN11Application5YieldEv");
        while (yield && !m_answered) yield();
        return result();
    }
    sal_Int16 result() const { return m_urls.isEmpty() ? ExecutableDialogResults::CANCEL : ExecutableDialogResults::OK; }

    QString m_title, m_start;
    QStringList m_urls;
    int m_filter = 0;
    std::atomic<bool> m_answered = false;
    uno::Reference<XDialogClosedListener> m_listener;
};
QMutex Question::s_lock;
QMap<int, std::pair<uno::Reference<uno::XInterface>, Question *>> Question::s_open;

const char filePicker[] = "org.kde.tokamakoffice.FilePicker", folderPicker[] = "org.kde.tokamakoffice.FolderPicker";

class Files final : public cppu::WeakImplHelper5<XFilePicker3, XFilePickerControlAccess, lang::XInitialization, XAsynchronousExecutableDialog, lang::XServiceInfo>, public Question
{
public:
    // XExecutableDialog
    void SAL_CALL setTitle(const OUString &title) override { m_title = text(title); }
    sal_Int16 SAL_CALL execute() override
    {
        askFile();
        return wait();
    }
    // XAsynchronousExecutableDialog
    void SAL_CALL setDialogTitle(const OUString &title) override { m_title = text(title); }
    void SAL_CALL startExecuteModal(const uno::Reference<XDialogClosedListener> &listener) override
    {
        m_listener = listener;
        askFile();
    }
    // XFilePicker
    void SAL_CALL setMultiSelectionMode(sal_Bool several) override { m_several = several; }
    void SAL_CALL setDefaultName(const OUString &name) override { m_name = text(name); }
    void SAL_CALL setDisplayDirectory(const OUString &folder) override { m_start = text(folder); }
    OUString SAL_CALL getDisplayDirectory() override { return office(m_urls.isEmpty() ? m_start : m_urls.first().section(QLatin1Char('/'), 0, -2)); }
    uno::Sequence<OUString> SAL_CALL getFiles() override { return getSelectedFiles(); }
    uno::Sequence<OUString> SAL_CALL getSelectedFiles() override
    {
        uno::Sequence<OUString> files(sal_Int32(m_urls.size()));
        for (qsizetype i = 0; i < m_urls.size(); ++i) files.getArray()[i] = office(m_urls.at(i));
        return files;
    }
    // XFilterManager, XFilterGroupManager
    void SAL_CALL appendFilter(const OUString &title, const OUString &patterns) override { m_filters.append(QCborArray{text(title), text(patterns)}); }
    void SAL_CALL setCurrentFilter(const OUString &title) override
    {
        for (qsizetype i = 0; i < m_filters.size(); ++i)
            if (m_filters.at(i).toArray().at(0).toString() == text(title)) m_filter = int(i);
    }
    OUString SAL_CALL getCurrentFilter() override { return office(m_filters.at(m_filter).toArray().at(0).toString()); }
    void SAL_CALL appendFilterGroup(const OUString &, const uno::Sequence<beans::StringPair> &filters) override
    {
        for (sal_Int32 i = 0; i < filters.getLength(); ++i) appendFilter(filters[i].First, filters[i].Second);
    }
    // XFilePickerControlAccess: the desktop's dialog has none of these, so they stay as LibreOffice set them.
    void SAL_CALL setValue(sal_Int16 control, sal_Int16 action, const uno::Any &value) override
    {
        uno::Sequence<OUString> items;
        OUString item;
        if (action == ControlActions::ADD_ITEMS && (value >>= items))
            for (sal_Int32 i = 0; i < items.getLength(); ++i) m_items[control].append(text(items[i]));
        else if (action == ControlActions::ADD_ITEM && (value >>= item))
            m_items[control].append(text(item));
        else
            m_values[control] = value;
    }
    uno::Any SAL_CALL getValue(sal_Int16 control, sal_Int16 action) override
    {
        const QStringList items = m_items.value(control);
        if (items.isEmpty()) return m_values.value(control, control == ExtendedFilePickerElementIds::CHECKBOX_AUTOEXTENSION ? uno::Any(true) : uno::Any());
        sal_Int32 chosen = 0;
        m_values.value(control) >>= chosen;
        if (action == ControlActions::GET_SELECTED_ITEM_INDEX) return uno::Any(chosen);
        return uno::Any(office(items.value(chosen)));
    }
    void SAL_CALL setLabel(sal_Int16, const OUString &) override {}
    OUString SAL_CALL getLabel(sal_Int16) override { return {}; }
    void SAL_CALL enableControl(sal_Int16, sal_Bool) override {}
    // XInitialization
    void SAL_CALL initialize(const uno::Sequence<uno::Any> &arguments) override
    {
        for (sal_Int32 i = 0; i < arguments.getLength(); ++i) {
            beans::NamedValue named;
            sal_Int16 kind = 0;
            if (arguments[i] >>= named) {
                if (named.Name != OUString("TemplateDescription") || !(named.Value >>= kind)) continue;
            } else if (!(arguments[i] >>= kind)) {
                continue;
            }
            m_save = (kind >= TemplateDescription::FILESAVE_SIMPLE && kind <= TemplateDescription::FILESAVE_AUTOEXTENSION_TEMPLATE) || kind == TemplateDescription::FILESAVE_AUTOEXTENSION;
        }
    }
    // Nothing to tell it, but only this holds it while it is being made.
    void SAL_CALL addFilePickerListener(const uno::Reference<XFilePickerListener> &listener) override { m_watcher = listener; }
    void SAL_CALL removeFilePickerListener(const uno::Reference<XFilePickerListener> &) override { m_watcher.clear(); }
    void SAL_CALL cancel() override {}
    void SAL_CALL dispose() override { m_watcher.clear(); }
    void SAL_CALL addEventListener(const uno::Reference<lang::XEventListener> &) override {}
    void SAL_CALL removeEventListener(const uno::Reference<lang::XEventListener> &) override {}
    OUString SAL_CALL getImplementationName() override { return OUString::createFromAscii(filePicker); }
    sal_Bool SAL_CALL supportsService(const OUString &) override { return true; }
    uno::Sequence<OUString> SAL_CALL getSupportedServiceNames() override { return {}; }

private:
    void askFile()
    {
        ask({{QLatin1String("save"), m_save}, {QLatin1String("several"), m_several}, {QLatin1String("name"), m_name}, {QLatin1String("filters"), m_filters}, {QLatin1String("filter"), m_filter}},
            static_cast<cppu::OWeakObject *>(this));
    }

    uno::Reference<XFilePickerListener> m_watcher;
    QString m_name;
    QCborArray m_filters;
    bool m_save = false, m_several = false;
    QMap<sal_Int16, uno::Any> m_values;
    QMap<sal_Int16, QStringList> m_items;
};

class Folder final : public cppu::WeakImplHelper3<XFolderPicker2, XAsynchronousExecutableDialog, lang::XServiceInfo>, public Question
{
public:
    void SAL_CALL setTitle(const OUString &title) override { m_title = text(title); }
    void SAL_CALL setDialogTitle(const OUString &title) override { m_title = text(title); }
    sal_Int16 SAL_CALL execute() override
    {
        askFolder();
        return wait();
    }
    void SAL_CALL startExecuteModal(const uno::Reference<XDialogClosedListener> &listener) override
    {
        m_listener = listener;
        askFolder();
    }
    void SAL_CALL setDisplayDirectory(const OUString &folder) override { m_start = text(folder); }
    OUString SAL_CALL getDisplayDirectory() override { return office(m_start); }
    OUString SAL_CALL getDirectory() override { return office(m_urls.value(0)); }
    void SAL_CALL setDescription(const OUString &) override {}
    void SAL_CALL cancel() override {}
    OUString SAL_CALL getImplementationName() override { return OUString::createFromAscii(folderPicker); }
    sal_Bool SAL_CALL supportsService(const OUString &) override { return true; }
    uno::Sequence<OUString> SAL_CALL getSupportedServiceNames() override { return {}; }

private:
    void askFolder() { ask({{QLatin1String("folder"), true}}, static_cast<cppu::OWeakObject *>(this)); }
};

// Makes them, under the names LibreOffice asks for.
template<typename Picker> class Maker final : public cppu::WeakImplHelper2<lang::XSingleComponentFactory, lang::XServiceInfo>
{
public:
    Maker(const char *name, uno::Sequence<OUString> services) : m_name(OUString::createFromAscii(name)), m_services(std::move(services)) {}
    uno::Reference<uno::XInterface> SAL_CALL createInstanceWithContext(const uno::Reference<uno::XComponentContext> &) override { return static_cast<cppu::OWeakObject *>(new Picker); }
    uno::Reference<uno::XInterface> SAL_CALL createInstanceWithArgumentsAndContext(const uno::Sequence<uno::Any> &arguments, const uno::Reference<uno::XComponentContext> &context) override
    {
        const auto made = createInstanceWithContext(context);
        if (const uno::Reference<lang::XInitialization> it(made, uno::UNO_QUERY); it.is()) it->initialize(arguments);
        return made;
    }
    OUString SAL_CALL getImplementationName() override { return m_name; }
    sal_Bool SAL_CALL supportsService(const OUString &) override { return true; }
    uno::Sequence<OUString> SAL_CALL getSupportedServiceNames() override { return m_services; }

private:
    const OUString m_name;
    const uno::Sequence<OUString> m_services;
};
}

void FilePicker::install(const QByteArray &install, std::function<void(const QCborMap &)> ask)
{
    s_ask = std::move(ask);
    s_office = install;
    const uno::Reference<container::XSet> services(Script::services(install), uno::UNO_QUERY);
    if (!services.is()) return;
    for (const char *own : {"com.sun.star.comp.svt.FilePicker", "com.sun.star.svtools.OfficeFilePicker", "com.sun.star.comp.svt.FolderPicker", "com.sun.star.svtools.OfficeFolderPicker"}) {
        try {
            services->remove(uno::Any(OUString::createFromAscii(own)));
        } catch (const uno::Exception &) {
            // Another version has it by another name.
        }
    }
    const auto names = [](const char *one, const char *other) {
        uno::Sequence<OUString> both(2);
        both.getArray()[0] = OUString::createFromAscii(one);
        both.getArray()[1] = OUString::createFromAscii(other);
        return both;
    };
    try {
        services->insert(uno::Any(uno::Reference<lang::XServiceInfo>(new Maker<Files>(filePicker, names("com.sun.star.ui.dialogs.FilePicker", "com.sun.star.ui.dialogs.OfficeFilePicker")))));
        services->insert(uno::Any(uno::Reference<lang::XServiceInfo>(new Maker<Folder>(folderPicker, names("com.sun.star.ui.dialogs.FolderPicker", "com.sun.star.ui.dialogs.OfficeFolderPicker")))));
    } catch (const uno::Exception &exception) {
        qWarning("No file dialogs: %s", qPrintable(text(exception.Message)));
    }
}

void FilePicker::answer(int id, const QStringList &urls, int filter)
{
    Script::within(s_office, [&] {
        std::pair<uno::Reference<uno::XInterface>, Question *> open;
        {
            QMutexLocker lock(&Question::s_lock);
            open = Question::s_open.take(id);
        }
        if (open.second) open.second->take(urls, filter);
    });
}
