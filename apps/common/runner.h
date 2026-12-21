#pragma once
#include <QObject>
#include <QStringList>

// Runs kilnctl for the QML front ends. Reads run unprivileged; changes go
// through pkexec, which the polkit policy limits to /usr/bin/kilnctl.
// kilnctl itself validates every argument, so the GUI never runs as root
// and cannot ask root to do anything kilnctl would not do from the CLI.
class Runner : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool live READ live CONSTANT)
public:
    using QObject::QObject;
    bool busy() const { return m_busy; }
    bool live() const;

    // tag comes back in finished() so QML knows which request ended.
    Q_INVOKABLE void query(const QString &tag, const QStringList &args);   // kilnctl --json <args>
    Q_INVOKABLE void change(const QString &tag, const QStringList &args);  // pkexec kilnctl --yes <args>
    Q_INVOKABLE bool launch(const QString &program, const QStringList &args = {});

    Q_INVOKABLE bool autostart() const;
    Q_INVOKABLE void setAutostart(bool on);

signals:
    void busyChanged();
    void output(const QString &line);
    void finished(const QString &tag, int code, const QString &out, const QString &err);

private:
    void start(const QString &tag, const QString &program, const QStringList &args, bool stream);
    bool m_busy = false;
};
