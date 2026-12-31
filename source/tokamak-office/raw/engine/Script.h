// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QByteArray>
#include <QHash>
#include <QJSEngine>
#include <QObject>
#include <QSet>

#include <functional>

#include <com/sun/star/lang/XSingleServiceFactory.hpp>
#include <com/sun/star/script/XInvocation2.hpp>
#include <com/sun/star/script/XTypeConverter.hpp>
#include <com/sun/star/uno/XComponentContext.hpp>

// The functions of engine/scripts/, JavaScript that sees LibreOffice's own objects
// (UNO, as its macros do): for all that LibreOfficeKit has no word for. An object
// comes as a proxy: properties, methods, [index] and ["name"], for…of.
class Script : public QObject
{
    Q_OBJECT

public:
    explicit Script(const QByteArray &install);

    // Runs `what` in the thread LibreOffice's main loop runs in, and waits for it. That thread holds
    // LibreOffice all the while, so nothing is said to the window of what happens in between; and it
    // is the only one a Script is made and called in. False when LibreOffice is out of reach.
    static bool within(const QByteArray &install, const std::function<void()> &what);

    // Presses a button that stays down, of the dialog open now, as LibreOffice's tests of its dialogs do. Not called
    // in the thread of its main loop, which does the pressing. False when there is no such button.
    static bool press(const QByteArray &install, const QString &name);

    // LibreOffice's own context, for what the engine gives it.
    static const com::sun::star::uno::Reference<com::sun::star::uno::XComponentContext> &office(const QByteArray &install);
    // What its own code makes its objects with: not the maker of that context, there are two of them.
    static com::sun::star::uno::Reference<com::sun::star::uno::XInterface> services(const QByteArray &install);

    // `name` is "file.function"; arguments and answer are JSON. Empty with `error` set when it went wrong.
    QByteArray call(const QString &name, const QByteArray &arguments, QString *error);
    // Whether the last one left a step of Undo.
    bool leftStep() const { return m_leftStep; }

    // For the scripts, through scripts/uno.js.
    Q_INVOKABLE QJSValue context();
    Q_INVOKABLE QJSValue get(int object, const QString &name);
    Q_INVOKABLE void set(int object, const QString &name, const QJSValue &value);
    Q_INVOKABLE QJSValue invoke(int object, const QString &name, const QJSValue &arguments);
    Q_INVOKABLE bool has(int object, const QString &name);
    Q_INVOKABLE bool isMethod(int object, const QString &name);
    // An enumeration, sequence or container as an array.
    Q_INVOKABLE QJSValue list(int object);
    Q_INVOKABLE bool supports(int object, const QString &service);
    Q_INVOKABLE bool same(int one, int other);
    // What a frame says of a command (".uno:Bold"): "unknown", "disabled" or "enabled".
    Q_INVOKABLE QString stateOf(int frame, const QString &command);
    // What LibreOffice calls an object by in what it says of a slide show, as text.
    Q_INVOKABLE QString hash(int object);
    Q_INVOKABLE QString shapeHash(int object);
    // Puts a step of Undo that does `undo`, and `redo` the other way: lists of [object, "Property" or "method", [values]].
    Q_INVOKABLE void undoStep(int manager, const QString &title, const QJSValue &undo, const QJSValue &redo);
    // Keeps an object for the scripts that run after this one, until it is released.
    Q_INVOKABLE void hold(int object);
    Q_INVOKABLE void release(int object);
    // A struct of LibreOffice's, checked and filled.
    Q_INVOKABLE QJSValue make(const QString &type, const QJSValue &members);
    // A value of a type, where LibreOffice will not turn it into that by itself.
    Q_INVOKABLE QJSValue typed(const QString &type, const QJSValue &value);
    // A step for LibreOffice's Undo, for what it keeps none of: two functions, that find their objects anew.
    Q_INVOKABLE QJSValue step(const QString &title, const QJSValue &undo, const QJSValue &redo);
    // Folds or opens a group of columns or rows; all of a level and further in, with -1 for its number.
    Q_INVOKABLE void fold(bool columns, int level, int number, bool folded) { foldGroup(columns, level, number, folded); }
    std::function<void(bool, int, int, bool)> foldGroup;
    // How wide a text without pages is, in pixels at 100%, or 0 with pages.
    Q_INVOKABLE void keepWidth(int width);
    static bool pageless();

private:
    using Any = com::sun::star::uno::Any;
    using Object = com::sun::star::uno::Reference<com::sun::star::script::XInvocation2>;

    bool prepare();
    Object at(int object);
    QJSValue keep(const Any &any);
    QJSValue toScript(const Any &any);
    Any toUno(const QJSValue &value);
    Any toStruct(const QString &type, const QJSValue &members);
    void forget();
    // Runs what may throw one of LibreOffice's exceptions, which becomes one of JavaScript's.
    template<typename What> auto guarded(What what) -> decltype(what());

    const QByteArray m_install;
    QJSEngine m_engine;
    QJSValue m_wrap;
    com::sun::star::uno::Reference<com::sun::star::uno::XComponentContext> m_context;
    com::sun::star::uno::Reference<com::sun::star::script::XTypeConverter> m_converter;
    com::sun::star::uno::Reference<com::sun::star::lang::XSingleServiceFactory> m_invocation;
    // What the script now running holds.
    QHash<int, Any> m_objects;
    QHash<int, Object> m_invocations;
    QSet<int> m_held;
    int m_next = 1;
    bool m_leftStep = false;
    bool m_running = false;
};
