// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickWindow>
#include <QtQml/qqml.h>

// A one-line text field lets go of the keys when the pointer is pressed
// somewhere else in `window` that does not take them itself - the preview,
// the sidebar's empty space, a label - so after typing a filter, a click on
// the picture and Space plays rather than typing into the filter. A press on
// the field's own control (a spin box's arrows, a search field's clear
// button) or inside a popup leaves it be. Saving and closing commit the typing.
class FieldFocus : public QObject {
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QQuickWindow *window READ window WRITE setWindow NOTIFY windowChanged)

public:
    explicit FieldFocus(QObject *parent = nullptr) : QObject(parent) {}

    QQuickWindow *window() const { return m_window; }
    void setWindow(QQuickWindow *window);

    // What is typed in a window's field and not yet left, written now as
    // leaving writes it: its control lets go of the keys and the field takes them back.
    static void commitTyping();

signals:
    void windowChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void pressed(QPointF scenePos);

    QPointer<QQuickWindow> m_window;
};
