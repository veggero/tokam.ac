// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "OfficeDocument.h"

// One of LibreOffice's commands in a document, as a button needs it: whether it
// can be used, whether it is on, what it is set to. Before LibreOffice has said
// anything of a command it counts as usable: many never say.
class OfficeCommand : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(OfficeDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    // With or without ".uno:".
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY nameChanged)
    Q_PROPERTY(bool enabled READ enabled NOTIFY stateChanged)
    Q_PROPERTY(bool checked READ checked NOTIFY stateChanged)
    // As text ("12", "Liberation Serif"), or a map for the commands that say more; undefined when it has none.
    Q_PROPERTY(QVariant value READ value NOTIFY stateChanged)

public:
    explicit OfficeCommand(QObject *parent = nullptr);
    ~OfficeCommand() override;

    OfficeDocument *document() const { return m_document; }
    void setDocument(OfficeDocument *document);
    QString name() const { return m_name; }
    void setName(const QString &name);
    bool enabled() const;
    bool checked() const;
    QVariant value() const;

    Q_INVOKABLE void trigger(const QVariantMap &arguments = {});

    void stateArrived() { Q_EMIT stateChanged(); }
    void documentGone();

Q_SIGNALS:
    void documentChanged();
    void nameChanged();
    void stateChanged();

private:
    void rewatch();
    QPointer<OfficeDocument> m_document;
    QString m_name;
};
