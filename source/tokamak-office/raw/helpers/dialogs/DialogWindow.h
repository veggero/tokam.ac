// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "DialogControl.h"

#include <QMultiHash>
#include <QPointer>
#include <QRect>

class DialogModel;

// One window of LibreOffice's that is open: a dialog, a question, a popup or a menu, all told as controls;
// or one only LibreOffice can draw, which is a picture.
class DialogWindow : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("Opened by LibreOffice")
    Q_PROPERTY(QString id READ id CONSTANT)
    Q_PROPERTY(Kind kind READ kind CONSTANT)
    Q_PROPERTY(QString title READ title NOTIFY titleChanged)
    // LibreOffice's name for the dialog.
    Q_PROPERTY(QString name READ name CONSTANT)
    Q_PROPERTY(DialogControl *content READ content NOTIFY contentChanged)
    // The buttons at the end, and the one Enter presses.
    Q_PROPERTY(QList<DialogControl *> buttons READ buttons NOTIFY contentChanged)
    Q_PROPERTY(DialogControl *defaultButton READ defaultButton NOTIFY contentChanged)
    // The pages, when the dialog is nothing but pages.
    Q_PROPERTY(DialogControl *pages READ pages NOTIFY contentChanged)
    Q_PROPERTY(bool modal READ modal CONSTANT)
    // Made small, for cells to be picked behind it.
    Q_PROPERTY(bool collapsed READ collapsed NOTIFY contentChanged)
    // Where a popup belongs: a control, or a place in the document.
    Q_PROPERTY(DialogControl *owner READ owner CONSTANT)
    Q_PROPERTY(QString ownerName READ ownerName CONSTANT)
    Q_PROPERTY(QPoint place READ place CONSTANT)
    // The window, popup or menu that shows it, for others to open over.
    Q_PROPERTY(QObject *shownBy MEMBER m_shownBy NOTIFY shownByChanged)
    // Of a picture.
    Q_PROPERTY(QSize size READ size NOTIFY sizeChanged)

public:
    enum Kind { Dialog, Question, Popup, Menu, Picture };
    Q_ENUM(Kind)

    DialogWindow(DialogModel *model, const QString &id, Kind kind);

    QString id() const { return m_id; }
    Kind kind() const { return m_kind; }
    QString title() const { return m_title; }
    void setTitle(const QString &title);
    QString name() const { return m_name; }
    DialogControl *content() const { return m_content; }
    QList<DialogControl *> buttons() const { return m_buttons; }
    DialogControl *defaultButton() const { return m_default; }
    DialogControl *pages() const { return m_pages; }
    bool modal() const { return m_modal; }
    bool collapsed() const { return m_collapsed; }
    DialogControl *owner() const { return m_owner; }
    QString ownerName() const { return m_ownerName; }
    QPoint place() const { return m_place; }
    QSize size() const { return m_size; }
    void setSize(QSize size);

    void read(const QVariantMap &json);
    void update(const QVariantMap &control);
    void act(const QVariantMap &data);

    Q_INVOKABLE DialogControl *find(const QString &name) const;
    // What Enter and Escape do.
    Q_INVOKABLE void accept();
    Q_INVOKABLE void close();
    // A line of a menu, by LibreOffice's name for it.
    Q_INVOKABLE void choose(const QString &line);
    // What a button of the dialog answers, or -1 for one that does something else.
    Q_INVOKABLE int response(DialogControl *button) const;
    // The control the cursor starts in.
    Q_INVOKABLE DialogControl *startsAt() const { return m_wanted; }

    // For the controls.
    void send(const QString &name, const QString &command, const QVariant &data, const QString &type);
    void click(DialogControl *button);
    // The one that was on before `radio`, off now.
    DialogControl *clearGroup(DialogControl *radio);
    void learn(DialogControl *control) { m_controls.insert(control->name(), control); }
    void forget(DialogControl *control);
    // LibreOffice puts the cursor there; or it was put there by a person, which LibreOffice then says again.
    void wantFocus(DialogControl *control);
    void tellFocus(DialogControl *control) { m_told.append(control); }
    void arrangeSoon();

Q_SIGNALS:
    void titleChanged();
    void contentChanged();
    void sizeChanged();
    void shownByChanged();
    // The picture has changed here.
    void invalidated(const QRect &area);

private:
    void arrange();

    DialogModel *const m_model;
    const QString m_id;
    const Kind m_kind;
    QString m_title;
    QString m_name;
    bool m_modal = true;
    bool m_collapsed = false;
    bool m_arranging = false;
    QPointer<DialogControl> m_content;
    QList<DialogControl *> m_buttons;
    QPointer<DialogControl> m_default;
    QPointer<DialogControl> m_pages;
    QPointer<DialogControl> m_wanted;
    QList<const DialogControl *> m_told;
    QPointer<DialogControl> m_owner;
    QString m_ownerName;
    QPoint m_place;
    QPointer<QObject> m_shownBy;
    QSize m_size;
    QVariantMap m_responses;
    QMultiHash<QString, DialogControl *> m_controls;
};
