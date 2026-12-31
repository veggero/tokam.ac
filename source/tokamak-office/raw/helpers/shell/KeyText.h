// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QKeySequence>
#include <QObject>
#include <QStringList>
#include <QVariant>
#include <QtQml/qqml.h>

// Key sequences as QML's Keymap writes them - a StandardKey or a portable
// string like "Ctrl+Shift+Z" - read the way this system spells them, and
// matched against a key press.
class KeyText : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit KeyText(QObject *parent = nullptr) : QObject(parent) {}

    // Every binding `keys` stands for, a StandardKey expanding to all of the platform's.
    static QList<QKeySequence> sequences(const QVariantList &keys) {
        QList<QKeySequence> out;
        for (const QVariant &k : keys) {
            if (k.metaType().id() == QMetaType::QString) {
                const QKeySequence s(k.toString(), QKeySequence::PortableText);
                if (!s.isEmpty()) out.append(s);
            } else {
                out.append(QKeySequence::keyBindings(QKeySequence::StandardKey(k.toInt())));
            }
        }
        return out;
    }

    // What a person reads for `keys`: one entry per binding, in the local words for the keys.
    Q_INVOKABLE QStringList texts(const QVariantList &keys) const {
        QStringList out;
        for (const QKeySequence &s : sequences(keys)) {
            const QString text = s.toString(QKeySequence::NativeText);
            if (!out.contains(text)) out.append(text);
        }
        return out;
    }

    // A press as a portable binding ("Ctrl+Shift+K"), or "" for a modifier on its own.
    Q_INVOKABLE QString portable(int key, int modifiers) const {
        if (key == Qt::Key_Backtab) {
            key = Qt::Key_Tab;
            modifiers |= Qt::ShiftModifier;
        }
        if (key == 0 || key == Qt::Key_unknown || key == Qt::Key_Shift || key == Qt::Key_Control || key == Qt::Key_Alt
            || key == Qt::Key_Meta || key == Qt::Key_AltGr || key == Qt::Key_Super_L || key == Qt::Key_Super_R)
            return {};
        const auto mods = Qt::KeyboardModifiers(modifiers & (Qt::ShiftModifier | Qt::ControlModifier | Qt::AltModifier | Qt::MetaModifier));
        return QKeySequence(QKeyCombination(mods, Qt::Key(key))).toString(QKeySequence::PortableText);
    }

    // Whether a press of `key` with `modifiers` is one of `keys`. The keypad
    // flag is dropped, so Enter on the keypad is Enter, and Backtab is read
    // as the Shift+Tab it is.
    Q_INVOKABLE bool matches(int key, int modifiers, const QVariantList &keys) const {
        if (key == Qt::Key_Backtab) {
            key = Qt::Key_Tab;
            modifiers |= Qt::ShiftModifier;
        }
        const QKeyCombination press(Qt::KeyboardModifiers(modifiers & ~Qt::KeypadModifier), Qt::Key(key));
        for (const QKeySequence &s : sequences(keys)) {
            if (s.count() == 1 && s[0] == press) return true;
            // "+" and "%" are typed with Shift on most layouts, and arrive with it.
            const int k = press.key();
            const bool symbol = k > Qt::Key_Space && k <= Qt::Key_AsciiTilde && !(k >= Qt::Key_A && k <= Qt::Key_Z);
            if (s.count() == 1 && s[0].keyboardModifiers() == Qt::NoModifier && k == s[0].key()
                && press.keyboardModifiers() == Qt::ShiftModifier && symbol)
                return true;
        }
        return false;
    }
};
