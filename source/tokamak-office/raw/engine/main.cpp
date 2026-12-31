// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Engine.h"

#include <QByteArray>
#include <QCoreApplication>
#include <cstdio>
#include <cstdlib>
#include <sys/prctl.h>
#include <signal.h>

// tokamak-office-engine SOCKET TILES PROFILE LIBREOFFICE: started by the window, never by hand.
int main(int argc, char *argv[])
{
    if (argc != 5) {
        std::fputs("This is a part of Tokamak Office, which starts it by itself.\n", stderr);
        return 2;
    }
    // Gone with the window, however it ends.
    prctl(PR_SET_PDEATHSIG, SIGKILL);
    // For the scripts' engine; its event loop never runs.
    QCoreApplication app(argc, argv);
    Engine engine(std::atoi(argv[1]), std::atoi(argv[2]));
    return engine.run(QByteArray(argv[3]), QByteArray(argv[4]));
}
