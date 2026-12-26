// An isolated integration-test peer, built only with LEDGER_SYNC_HARNESS=ON.
#include "backend.h"
#include "localsync.h"
#include <QCoreApplication>
#include <QDir>
#include <QJsonDocument>
#include <QSaveFile>
#include <QTimer>
#include <QTextStream>

int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    const auto args=app.arguments();
    if(args.size()!=3 || !QDir(args[1]).isEmpty()) return 2;
    Backend backend(nullptr,args[1]);
    if(!backend.saveRecord("accounts",{{"id","lan-wallet"},{"name","LAN sync wallet"},{"currency","LKR"},{"amount",321000}})) return 3;
    LocalSync sync(&backend,nullptr,true);
    bool offered=false;
    QObject::connect(&sync,&LocalSync::changed,&app,[&]{
        const auto state=sync.state();
        if(!state["error"].toString().isEmpty()) QTextStream(stderr)<<state["error"].toString()<<Qt::endl;
        if(!offered && !state["code"].toString().isEmpty()) {
            auto offer=LocalSync::parsePairing(state["code"].toString(),true);
            // Android Emulator's documented alias for the host's loopback.
            offer["host"]="10.0.2.2";
            const auto code="ledger-sync://pair/"+QJsonDocument(offer).toJson(QJsonDocument::Compact).toBase64(QByteArray::Base64UrlEncoding|QByteArray::OmitTrailingEquals);
            QSaveFile file(args[2]);file.setDirectWriteFallback(false);
            if(!file.open(QIODevice::WriteOnly) || !file.setPermissions(QFile::ReadOwner|QFile::WriteOwner) || file.write(code)!=code.size() || !file.commit()) {app.exit(4);return;}
            offered=true;
        }
        // Approval is automatic only in this explicitly built, isolated fixture.
        if(!state["approval"].toString().isEmpty()) sync.approve(true);
    });
    QTimer::singleShot(0,&app,[&]{sync.host("127.0.0.1");});
    QTimer::singleShot(300000,&app,[&]{app.exit(5);});
    return app.exec();
}
