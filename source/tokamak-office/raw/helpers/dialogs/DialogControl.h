// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "DialogPictures.h"
#include "DialogRows.h"

#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QQuickItem>
#include <QTimer>
#include <QVariantMap>

Q_MOC_INCLUDE("DialogWindow.h")
class DialogWindow;
class DialogControl;

// What is inside a control, for a Repeater: what stays keeps its items, with the cursor in them.
class DialogParts : public QAbstractListModel
{
    Q_OBJECT

public:
    using QAbstractListModel::QAbstractListModel;
    int rowCount(const QModelIndex &parent = {}) const override { return parent.isValid() ? 0 : int(m_parts.size()); }
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override { return {{Qt::UserRole, "part"}}; }
    const QList<DialogControl *> &all() const { return m_parts; }
    void replace(const QList<DialogControl *> &parts);

private:
    QList<DialogControl *> m_parts;
};

// One control of one of LibreOffice's dialogs, kept up to date while the item that shows it stays.
class DialogControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("Described by LibreOffice")
    Q_PROPERTY(QString name READ name CONSTANT)
    Q_PROPERTY(QString type READ type CONSTANT)
    Q_PROPERTY(DialogWindow *window READ window CONSTANT)
    Q_PROPERTY(DialogControl *parentControl READ parentControl NOTIFY arranged)
    // What it says, "&" before the letter that goes with Alt; and without it.
    Q_PROPERTY(QString text READ text NOTIFY textChanged)
    Q_PROPERTY(QString plainText READ plainText NOTIFY textChanged)
    // What a screen reader calls it, and more words about it.
    Q_PROPERTY(QString label READ label NOTIFY valuesChanged)
    Q_PROPERTY(QString tip READ tip NOTIFY valuesChanged)
    Q_PROPERTY(bool enabled READ enabled NOTIFY enabledChanged)
    Q_PROPERTY(bool visible READ visible NOTIFY visibleChanged)
    // Everything else LibreOffice says of it, by its own names.
    Q_PROPERTY(QVariantMap values READ values NOTIFY valuesChanged)
    Q_PROPERTY(bool checked READ checked NOTIFY checkedChanged)
    Q_PROPERTY(QString picture READ picture NOTIFY pictureChanged)
    // The colour the picture is of, if only that: transparent for none in particular, invalid if it shows something. And whether it is drawn on white, or has an edge of its own.
    Q_PROPERTY(QColor swatch READ swatch NOTIFY pictureChanged)
    Q_PROPERTY(bool onWhite READ onWhite NOTIFY pictureChanged)
    Q_PROPERTY(bool edged READ edged NOTIFY pictureChanged)
    // Known before it is read, unlike the size LibreOffice tells, which may be in twips or hundredths of a millimetre.
    Q_PROPERTY(QSize pictureSize READ pictureSize NOTIFY pictureChanged)
    Q_PROPERTY(DialogRows *rows READ rows CONSTANT)
    Q_PROPERTY(QList<DialogControl *> children READ children NOTIFY childrenChanged)
    Q_PROPERTY(QAbstractListModel *parts READ parts CONSTANT)
    // The page shown, of tabs.
    Q_PROPERTY(int page READ page NOTIFY pageChanged)
    // What shows it, for a popup to open at.
    Q_PROPERTY(QQuickItem *item MEMBER m_item NOTIFY itemChanged)

    // How it sits in its form. A column of settings has its names on the left, all as wide as the widest,
    // and what they name on the right; LibreOffice only says which grid or box each thing is in.
    Q_PROPERTY(DialogControl *form READ form NOTIFY arranged)
    // It names what is on its right; and is one of those names on the left.
    Q_PROPERTY(bool isName READ isName NOTIFY arranged)
    Q_PROPERTY(bool atEdge READ atEdge NOTIFY arranged)
    // Alone on a line that starts at the left, after names: under what they name.
    Q_PROPERTY(bool alone READ alone NOTIFY arranged)
    // Nothing is on its right.
    Q_PROPERTY(bool last READ last NOTIFY arranged)
    // Its column in a grid and how many it takes, those with nothing in them too; and how many lines.
    Q_PROPERTY(int column READ column NOTIFY arranged)
    Q_PROPERTY(int span READ span NOTIFY arranged)
    Q_PROPERTY(int lines READ lines NOTIFY arranged)
    // A grid with names at its left.
    Q_PROPERTY(bool named READ named NOTIFY arranged)
    Q_PROPERTY(qreal nameWidth READ nameWidth NOTIFY nameWidthChanged)
    // The first thing beside such a name, and the form whose others like it are all as wide.
    Q_PROPERTY(DialogControl *fieldForm READ fieldForm NOTIFY arranged)
    Q_PROPERTY(qreal fieldWidth READ fieldWidth NOTIFY fieldWidthChanged)
    Q_PROPERTY(bool grows READ grows NOTIFY arranged)
    // A picture of how it will look, which nobody clicks in.
    Q_PROPERTY(bool preview READ isPreview CONSTANT)
    Q_PROPERTY(bool growsDown READ growsDown NOTIFY arranged)

public:
    DialogControl(DialogWindow *window, DialogControl *parent, const QString &name, const QString &type);

    QString name() const { return m_name; }
    QString type() const { return m_type; }
    DialogWindow *window() const { return m_window; }
    DialogControl *parentControl() const { return m_parent; }
    QString text() const { return m_text; }
    QString plainText() const;
    QString label() const;
    QString tip() const;
    bool enabled() const { return m_enabled; }
    bool visible() const { return (m_visible || m_isPage) && !m_ends; }
    QVariantMap values() const { return m_values; }
    QVariant value(QLatin1StringView name) const { return m_values.value(name); }
    bool checked() const { return m_checked; }
    QString picture() const { return m_picture.url; }
    QColor swatch() const { return m_picture.swatch; }
    bool onWhite() const { return m_picture.white; }
    bool edged() const { return m_picture.edged; }
    QSize pictureSize() const { return m_picture.size.expandedTo(QSize(0, 0)); }
    DialogRows *rows() { return &m_rows; }
    QList<DialogControl *> children() const { return m_parts.all(); }
    QAbstractListModel *parts() { return &m_parts; }
    int page() const { return m_page; }

    DialogControl *form() const { return m_form; }
    bool isName() const { return m_isName; }
    bool atEdge() const { return m_atEdge; }
    bool alone() const { return m_alone; }
    bool last() const { return m_last; }
    int column() const { return m_column; }
    int span() const { return m_span; }
    int lines() const { return m_lines; }
    bool named() const { return m_named; }
    qreal nameWidth() const { return m_names.width; }
    DialogControl *fieldForm() const { return m_isField ? m_section->m_form : nullptr; }
    qreal fieldWidth() const { return m_fieldsOf.width; }
    bool grows() const { return m_grows; }
    bool isPreview() const;
    bool growsDown() const { return m_growsDown; }

    // LibreOffice's description of it, tidied. Of an update, where it sits is not said again.
    void read(const QVariantMap &json, bool update);
    // One thing LibreOffice did to it: { action_type: "setText", … }.
    void act(const QVariantMap &data);
    // Works out how what is inside sits, in its form and in its group of that; `right` is what is on its own right.
    void arrange(DialogControl *form, DialogControl *section, bool left, const DialogControl *right = nullptr);
    // The end of that, once all is known.
    void settle();
    // A box with nothing to see in it.
    bool isEmpty() const;
    // The row of buttons that ends a dialog is not in its content.
    void setEnds(bool ends);
    void uncheck();
    // The description without the windows LibreOffice builds a control from.
    static QVariantMap tidy(const QVariantMap &json);

    // Tells LibreOffice; `type` is what it calls such a control there.
    Q_INVOKABLE void send(const QString &command, const QVariant &data = {});
    // Pressed, chosen, ticked. The answer comes back; what is shown changes at once.
    Q_INVOKABLE void click();
    Q_INVOKABLE void setChecked(bool checked);
    Q_INVOKABLE void choose(int index);
    Q_INVOKABLE void activate(int index);
    Q_INVOKABLE void expand(int index, bool expanded);
    Q_INVOKABLE void tick(int index, int column, bool on);
    Q_INVOKABLE void contextMenu(int index);
    Q_INVOKABLE void draw(int index, qreal scale);
    // Typed into: the words go to LibreOffice as they are, and what it says back of older ones is let by.
    Q_INVOKABLE void write(const QString &text);
    // Done with it: a number is now written LibreOffice's way.
    Q_INVOKABLE void finish();
    Q_INVOKABLE void step(int by);
    Q_INVOKABLE void focused();
    Q_INVOKABLE void showPage(int index);
    // A key for a drawing; false for one LibreOffice has no number for.
    Q_INVOKABLE bool key(int key, int modifiers, const QString &text);
    // An item says how wide a name of this form is.
    Q_INVOKABLE void measureName(DialogControl *name, qreal width);
    Q_INVOKABLE void measureField(DialogControl *field, qreal width);

    // "2.5 cm" as a number of `unit`, which may be written another way; NaN for something else.
    static double number(const QString &text, const QString &unit);
    static QString unitOf(const QString &text);

Q_SIGNALS:
    void textChanged();
    void enabledChanged();
    void visibleChanged();
    void valuesChanged();
    void checkedChanged();
    void pictureChanged();
    void childrenChanged();
    void pageChanged();
    void itemChanged();
    void arranged();
    void nameWidthChanged();
    void fieldWidthChanged();
    // LibreOffice puts the cursor here.
    void focusWanted();
    void selectionWanted(int start, int end);

private:
    void setText(const QString &text);
    void takeText(const QString &text);
    void setVisible(bool visible);
    void setEnabled(bool enabled);
    void setChildren(const QVariantList &children);
    bool isDate() const;
    bool isNumber() const;
    bool holdsText() const;
    // The first thing in it that is not a box.
    const DialogControl *first() const;
    bool holds(const QString &name) const;
    bool isBox() const;
    bool isTick() const;
    bool holdsWide() const;
    // Whether this is a text that is the name of that.
    bool names(const DialogControl *what) const;
    QString written(double value) const;
    QString typeToSend() const;

    DialogWindow *const m_window;
    DialogControl *m_parent;
    const QString m_name;
    const QString m_type;
    QString m_text;
    QString m_unit;
    // The last number as LibreOffice wrote it, to write others the same way.
    QString m_pattern;
    bool m_enabled = true;
    bool m_visible = true;
    bool m_ends = false;
    bool m_checked = false;
    // As LibreOffice drew it, and as it is shown.
    QString m_drawn;
    DialogPictures::Picture m_picture;
    QVariantMap m_values;
    DialogRows m_rows;
    DialogParts m_parts;
    int m_page = 0;
    // One of the pages of its parent, which are there without being shown.
    bool m_isPage = false;
    QPointer<QQuickItem> m_item;

    DialogControl *m_form = nullptr;
    bool m_isName = false;
    bool m_atEdge = false;
    bool m_alone = false;
    bool m_last = true;
    bool m_named = false;
    int m_column = 0;
    int m_span = 1;
    int m_lines = 1;
    DialogControl *m_section = nullptr;
    // Of a group: ticks in it have a field beside them; names of fields have come.
    bool m_ticksLead = false;
    bool m_choiceLeads = false;
    bool m_hasNames = false;
    // Of its grid: the column of what the names name, or -1; and the one its own room ends before.
    int m_fields = -1;
    int m_end = 0;
    bool m_grows = false;
    bool m_growsDown = false;
    bool m_isField = false;
    // Has something in it that is better wide: a list, a line to write in.
    bool m_wide = false;
    struct Widest {
        QHash<DialogControl *, qreal> each;
        qreal width = 0;
        bool take(DialogControl *control, qreal width);
    };
    Widest m_names, m_fieldsOf;

    // What was typed and not yet heard back, and what LibreOffice made of it meanwhile.
    QStringList m_sent;
    QString m_held;
    bool m_typing = false;
    bool m_holding = false;
    QTimer m_settle;
};
