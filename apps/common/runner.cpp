#include "runner.h"
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QStandardPaths>

static const QString distroctl = QStringLiteral("/usr/bin/distroctl");

bool Runner::live() const { return QFile::exists(QStringLiteral("/run/archiso")); }

void Runner::query(const QString &tag, const QStringList &args)
{
    start(tag, distroctl, QStringList{QStringLiteral("--json")} + args, false);
}

void Runner::change(const QString &tag, const QStringList &args)
{
    start(tag, QStringLiteral("pkexec"), QStringList{distroctl, QStringLiteral("--yes")} + args, true);
}

void Runner::start(const QString &tag, const QString &program, const QStringList &args, bool stream)
{
    auto *p = new QProcess(this);
    auto *out = new QByteArray;
    if (stream) {
        p->setProcessChannelMode(QProcess::MergedChannels);
        connect(p, &QProcess::readyRead, this, [this, p, out] {
            const QByteArray chunk = p->readAll();
            out->append(chunk);
            for (const auto &l : QString::fromUtf8(chunk).split(QLatin1Char('\n'), Qt::SkipEmptyParts))
                emit output(l);
        });
    }
    connect(p, &QProcess::finished, this, [this, p, out, tag, stream](int code, QProcess::ExitStatus st) {
        if (!stream)
            out->append(p->readAllStandardOutput());
        const QString err = stream ? QString() : QString::fromUtf8(p->readAllStandardError());
        // pkexec: 126 = dialog dismissed, 127 = not authorized.
        emit finished(tag, st == QProcess::NormalExit ? code : -1, QString::fromUtf8(*out), err);
        delete out;
        p->deleteLater();
        m_busy = false;
        emit busyChanged();
    });
    connect(p, &QProcess::errorOccurred, this, [this, p, tag](QProcess::ProcessError e) {
        if (e == QProcess::FailedToStart) {
            emit finished(tag, -1, QString(), p->program() + QStringLiteral(" could not be started"));
            p->deleteLater();
            m_busy = false;
            emit busyChanged();
        }
    });
    m_busy = true;
    emit busyChanged();
    p->start(program, args);
}

bool Runner::launch(const QString &program, const QStringList &args)
{
    return QProcess::startDetached(program, args);
}

static QString autostartOverride()
{
    return QStandardPaths::writableLocation(QStandardPaths::ConfigLocation)
        + QStringLiteral("/autostart/kiln-welcome.desktop");
}

// The system file in /etc/xdg/autostart starts the welcome app; a user copy
// with Hidden=true turns it off for that user (XDG autostart spec).
bool Runner::autostart() const
{
    QFile f(autostartOverride());
    if (!f.open(QIODevice::ReadOnly))
        return true;
    return !f.readAll().contains("Hidden=true");
}

void Runner::setAutostart(bool on)
{
    const QString path = autostartOverride();
    if (on) {
        QFile::remove(path);
        return;
    }
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile f(path);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        f.write("[Desktop Entry]\nType=Application\nName=Kiln Welcome\nHidden=true\n");
}
