// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QSet>
#include <QVariantList>
#include <QWindow>
#include <QtGui/qevent.h>
#include <QtQml/qqml.h>

// The keyboard's state as properties that change the moment it does: the
// modifiers held, the window the keys go to, whether a text field has the
// focus, and whether the focus is being moved with the keyboard rather than
// the pointer.
class ModifierWatcher : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(int modifiers READ modifiers NOTIFY modifiersChanged)
    // The window typed keys are for (WindowShortcuts::keyWindow), which an
    // Action bound to a key compares with its own: a window's Shortcuts know it.
    Q_PROPERTY(QWindow *keyWindow READ keyWindow NOTIFY keyWindowChanged)
    // Whether typing goes into a text field, which then keeps its own shortcuts.
    Q_PROPERTY(bool editingText READ editingText NOTIFY editingTextChanged)
    // Set by the keys that move the focus (Tab, the arrows, Home, End, Page
    // Up and Down), cleared by a press of the pointer: while it is set, the
    // item with the focus wears the focus mark (Studio.FocusFrame).
    Q_PROPERTY(bool keyboardNavigating READ keyboardNavigating NOTIFY keyboardNavigatingChanged)

public:
    explicit ModifierWatcher(QObject *parent = nullptr);

    int modifiers() const { return static_cast<int>(m_modifiers); }
    QWindow *keyWindow() const;
    bool editingText() const { return m_editingText; }
    bool keyboardNavigating() const { return m_keyboardNavigating; }

    // Whether a key that one of `keys` (Keymap bindings) is on its own is down
    // right now, as the stop key held while J or L is pressed.
    Q_INVOKABLE bool holding(const QVariantList &keys) const;

Q_SIGNALS:
    void modifiersChanged();
    void keyWindowChanged();
    void editingTextChanged();
    void keyboardNavigatingChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void set(Qt::KeyboardModifiers m);
    void readFocus(QObject *focus);
    void setNavigating(bool navigating);

    Qt::KeyboardModifiers m_modifiers = Qt::NoModifier;
    bool m_editingText = false;
    bool m_keyboardNavigating = false;
    QSet<int> m_held;
};
