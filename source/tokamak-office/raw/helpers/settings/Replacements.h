// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QAbstractListModel>
#include <QQmlEngine>

// What is put in the place of what is typed in a language, "teh" → "the", by what is typed. Written as LibreOffice
// writes it, where its own menus add to it too; its list of the language is copied there at the first change.
class Replacements : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    // A language's tag, or "und" for what holds in all of them.
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    // Only the rows this is in.
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY searchChanged)
    // Whether the list is other than LibreOffice's.
    Q_PROPERTY(bool changed READ changed NOTIFY listChanged)

public:
    enum Role { Typed = Qt::UserRole, Replacement };

    explicit Replacements(QObject *parent = nullptr);

    // [{ id, text }] of the languages there is a list for, after the one for all of them.
    Q_INVOKABLE static QVariantList languages();

    QString language() const { return m_language; }
    void setLanguage(const QString &language);
    QString search() const { return m_search; }
    void setSearch(const QString &search);
    bool changed() const;

    // What `typed` becomes, "" when nothing is said of it.
    Q_INVOKABLE QString of(const QString &typed) const;
    Q_INVOKABLE void put(const QString &typed, const QString &replacement);
    Q_INVOKABLE void remove(const QString &typed);
    Q_INVOKABLE void reset();
    // The row it is in, or -1.
    Q_INVOKABLE int rowOf(const QString &typed) const;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

Q_SIGNALS:
    void languageChanged();
    void searchChanged();
    void listChanged();

private:
    struct Entry {
        QString typed, replacement;
    };
    void load();
    void write();
    void show();
    QList<Entry>::iterator find(const QString &typed);

    QString m_language, m_search;
    QList<Entry> m_all;
    QList<Entry> m_shown;
};
