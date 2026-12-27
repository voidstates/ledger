#include "backend.h"
#include "localsync.h"
#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonParseError>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUuid>
#include <QUrl>
#include <QSet>
#include <QSettings>
#include <cmath>
#include <algorithm>

namespace {
constexpr qint64 maxMoney=100000000000LL;
QString id() { return QUuid::createUuid().toString(QUuid::WithoutBraces); }
bool money(const QJsonValue &v, bool positive=false) {
    const double n=v.toDouble(std::nan(""));
    return std::isfinite(n) && std::floor(n)==n && std::abs(n)<=maxMoney && (!positive || n>0);
}
QString localPath(QString p) { if(p.startsWith("file://")) p=QUrl(p).toLocalFile(); return p; }
bool writeNew(const QString &path, const QByteArray &bytes) {
    // Exports never replace an existing file, including another workspace.
    QFile f(path);
    if(!f.open(QIODevice::WriteOnly|QIODevice::NewOnly)) return false;
    const bool ok=f.write(bytes)==bytes.size() && f.flush();
    f.close();
    if(!ok) QFile::remove(path);
    return ok;
}
QString csv(const QString &s) { QString t=s; t.replace('"',"\"\""); return '"'+t+'"'; }
}
QStringList Backend::tables() { return {"accounts","categories","transactions","budgets","plans","goals","bills","debts"}; }
QJsonObject Backend::emptyDocument() {
    QJsonObject d{{"version",1}};
    for(const auto &t:tables()) d[t]=QJsonArray();
    return d;
}
Backend::Backend(QObject *parent,const QString &root):QObject(parent),m_root(root.isEmpty()?QStandardPaths::writableLocation(QStandardPaths::AppDataLocation):root),m_month(QDate::currentDate().toString("yyyy-MM")) {
    QDir().mkpath(m_root);
    m_doc=emptyDocument();
    QSettings settings(m_root+"/settings.ini",QSettings::IniFormat);
    m_reducedMotion=settings.value("reducedMotion",false).toBool();
    const auto code=settings.value("currency","USD").toString();
    if(QRegularExpression("^[A-Z]{3}$").match(code).hasMatch()) m_currency=code;
    selectWorkspace(settings.value("workspace","Personal").toString());
}
QString Backend::filePath() const { return m_root+"/"+m_workspace+".json"; }
bool Backend::fail(const QString &text) { m_error=text; emit changed(); return false; }
QStringList Backend::workspaces() const {
    QStringList out;
    for(const auto &f:QDir(m_root).entryList({"*.json"},QDir::Files)) out << f.chopped(5);
    return out;
}
void Backend::setMonth(const QString &v) { if(QDate::fromString(v+"-01",Qt::ISODate).isValid()) { m_month=v; emit changed(); } }
void Backend::setCurrency(const QString &v) { if(QRegularExpression("^[A-Z]{3}$").match(v).hasMatch()) { m_currency=v; QSettings(m_root+"/settings.ini",QSettings::IniFormat).setValue("currency",v); emit changed(); } }
void Backend::setReducedMotion(bool value) {
    if(value==m_reducedMotion) return;
    m_reducedMotion=value;
    QSettings(m_root+"/settings.ini",QSettings::IniFormat).setValue("reducedMotion",value);
    emit changed();
}
bool Backend::selectWorkspace(const QString &name) {
    if(m_syncBusy) return fail(tr("Sync is applying changes. Please try again in a moment."));
    if(!QRegularExpression("^[\\p{L}\\p{N} _-]{1,40}$").match(name).hasMatch()) return fail(tr("Use 1–40 letters, numbers, spaces, or dashes."));
    auto lock=std::make_unique<QLockFile>(m_root+"/"+name+".lock");
    if(name==m_workspace && m_lock) return true;
    if(!lock->tryLock(0)) return fail(tr("This workspace is open in another Ledger process."));
    QJsonObject doc=emptyDocument();
    QFile f(m_root+"/"+name+".json");
    if(f.exists()) {
        if(!f.open(QIODevice::ReadOnly)||f.size()>10000000) return fail(tr("Cannot read workspace or file exceeds 10 MB."));
        QJsonParseError e;
        auto parsed=QJsonDocument::fromJson(f.readAll(),&e);
        QString reason;
        if(e.error!=QJsonParseError::NoError || !parsed.isObject() || !validate(parsed.object(),&reason)) return fail(tr("Invalid workspace. Your original file was preserved."));
        doc=parsed.object();
    }
    QSettings(m_root+"/settings.ini",QSettings::IniFormat).setValue("workspace",name);
    m_workspace=name; m_lock=std::move(lock); m_doc=doc; m_undo.clear(); m_redo.clear();
    if(!f.exists()) return commit(doc,false);
    m_error.clear(); emit changed(); return true;
}
bool Backend::createWorkspace(const QString &name,bool demo) {
    if(workspaces().contains(name)) return fail(tr("A workspace with that name already exists."));
    if(!selectWorkspace(name)) return false;
    if(!demo) return true;
    auto d=emptyDocument();
    d["accounts"]=QJsonArray{QJsonObject{{"id","bank"},{"name","Everyday account"},{"currency","USD"},{"amount",428000},{"icon","wallet"}},QJsonObject{{"id","save"},{"name","Rainy day fund"},{"currency","USD"},{"amount",120000},{"icon","savings"}}};
    d["categories"]=QJsonArray{QJsonObject{{"id","food"},{"name","Food & groceries"},{"icon","basket"},{"color","#ffb375"}},QJsonObject{{"id","home"},{"name","Home"},{"icon","home"},{"color","#a6c9ee"}},QJsonObject{{"id","fun"},{"name","Little joys"},{"icon","star"},{"color","#e8b4d4"}},QJsonObject{{"id","work"},{"name","Salary"},{"icon","wallet"},{"color","#ace1bd"}}};
    const QString date=m_month+"-";
    d["transactions"]=QJsonArray{QJsonObject{{"id",id()},{"name","Monthly salary"},{"type","income"},{"amount",325000},{"account","bank"},{"category","work"},{"date",date+"01"}},QJsonObject{{"id",id()},{"name","Apartment rent"},{"type","expense"},{"amount",120000},{"account","bank"},{"category","home"},{"date",date+"03"}},QJsonObject{{"id",id()},{"name","Weekly groceries"},{"type","expense"},{"amount",8450},{"account","bank"},{"category","food"},{"date",date+"08"}},QJsonObject{{"id",id()},{"name","Coffee with friends"},{"type","expense"},{"amount",1850},{"account","bank"},{"category","fun"},{"date",date+"10"}}};
    d["budgets"]=QJsonArray{QJsonObject{{"id",id()},{"name","Groceries"},{"category","food"},{"currency","USD"},{"month",m_month},{"amount",40000}},QJsonObject{{"id",id()},{"name","Little joys"},{"category","fun"},{"currency","USD"},{"month",m_month},{"amount",20000}}};
    d["goals"]=QJsonArray{QJsonObject{{"id",id()},{"name","A little adventure"},{"currency","USD"},{"amount",250000},{"saved",120000}}};
    d["bills"]=QJsonArray{QJsonObject{{"id",id()},{"name","Internet"},{"currency","USD"},{"amount",5500},{"date",date+"28"},{"frequency","monthly"}},QJsonObject{{"id",id()},{"name","Music subscription"},{"currency","USD"},{"amount",1099},{"date",date+"27"},{"frequency","monthly"}}};
    d["plans"]=QJsonArray{QJsonObject{{"id",id()},{"name","Salary forecast"},{"type","income"},{"currency","USD"},{"month",m_month},{"amount",325000}},QJsonObject{{"id",id()},{"name","Living expenses"},{"type","expense"},{"currency","USD"},{"month",m_month},{"amount",180000}}};
    return commit(d);
}
bool Backend::validate(const QJsonObject &d,QString *reason) {
    auto bad=[&](const QString &s){*reason=s; return false;};
    if(d["version"].toInt()!=1) return bad(tr("Unsupported workspace version."));
    QSet<QString> accounts,categories,ids;
    for(const auto &t:tables()) {
        if(!d[t].isArray() || d[t].toArray().size()>20000) return bad(tr("Invalid record collection."));
        for(const auto &v:d[t].toArray()) {
            auto o=v.toObject(); auto key=o["id"].toString();
            if(key.isEmpty()||ids.contains(key)||o["name"].toString().trimmed().isEmpty()||o["name"].toString().size()>200) return bad(tr("Every record needs a unique ID and a name."));
            ids.insert(key);
            if(t=="accounts") accounts.insert(key);
            if(t=="categories") categories.insert(key);
        }
    }
    for(const auto &t:tables()) for(const auto &v:d[t].toArray()) {
        auto o=v.toObject();
        if(t=="categories") {
            if(o.contains("kind") && !QStringList{"income","expense","both"}.contains(o["kind"].toString())) return bad(tr("Choose income, expense, or both for a category."));
            const auto parent=o["parent"].toString();
            if(!parent.isEmpty() && (!categories.contains(parent)||parent==o["id"].toString())) return bad(tr("Choose a valid parent category."));
            QSet<QString> seen{o["id"].toString()}; QString next=parent;
            while(!next.isEmpty()) {
                if(seen.contains(next)) return bad(tr("Category parents cannot form a cycle."));
                seen.insert(next);
                for(const auto &c:d["categories"].toArray()) if(c.toObject()["id"].toString()==next) {next=c.toObject()["parent"].toString(); break;}
            }
            continue;
        }
        if(!money(o["amount"],t!="accounts")) return bad(tr("Enter a valid amount with at most two decimal places."));
        if(t!="transactions" && !QRegularExpression("^[A-Z]{3}$").match(o["currency"].toString()).hasMatch()) return bad(tr("Currency must be a three-letter uppercase code."));
        const QString cat=o["category"].toString();
        if(!cat.isEmpty()&&!categories.contains(cat)) return bad(tr("Choose an existing category."));
        if(t=="transactions") {
            if(!accounts.contains(o["account"].toString())) return bad(tr("Choose an existing account."));
            if(!QStringList{"income","expense","transfer"}.contains(o["type"].toString())) return bad(tr("Choose income, expense, or transfer."));
            if(o["type"]=="transfer") {
                QString from=o["account"].toString(),to=o["destination"].toString();
                if(!accounts.contains(to)||from==to) return bad(tr("Choose two different accounts for a transfer."));
                QString a,b;
                for(const auto &av:d["accounts"].toArray()) { auto ac=av.toObject(); if(ac["id"]==from) a=ac["currency"].toString(); if(ac["id"]==to) b=ac["currency"].toString(); }
                if(a!=b) return bad(tr("Transfers require accounts in the same currency."));
            }
        }
        if((t=="transactions"||t=="bills")&&!QDate::fromString(o["date"].toString(),Qt::ISODate).isValid()) return bad(tr("Use a valid date in YYYY-MM-DD format."));
        if((t=="plans"||t=="budgets")&&!QDate::fromString(o["month"].toString()+"-01",Qt::ISODate).isValid()) return bad(tr("Use a valid month in YYYY-MM format."));
        if(t=="plans" && o.contains("date") && (!QDate::fromString(o["date"].toString(),Qt::ISODate).isValid() || o["date"].toString().left(7)!=o["month"].toString())) return bad(tr("The planned date must be valid and within its month."));
        if(t=="plans"&&!QStringList{"income","expense"}.contains(o["type"].toString())) return bad(tr("A plan must be income or expense."));
        if(t=="bills"&&!QStringList{"once","monthly","yearly"}.contains(o["frequency"].toString())) return bad(tr("Choose a supported recurrence."));
        if((t=="goals"||t=="debts")&&(!money(o["saved"])||o["saved"].toDouble()<0||o["saved"].toDouble()>o["amount"].toDouble())) return bad(tr("Progress must be between zero and the target amount."));
    }
    return true;
}
bool Backend::commit(const QJsonObject &input,bool history) {
    if(m_syncBusy) return fail(tr("Sync is applying changes. Please try again in a moment."));
    auto doc=input;
    auto transactions=doc["transactions"].toArray();
    for(qsizetype i=0;i<transactions.size();++i) {
        auto r=transactions[i].toObject();
        for(const auto &k:QStringList{"category","destination","tags"}) if(!r.contains(k)) r[k]="";
        r.remove("currency");
        transactions[i]=r;
    }
    doc["transactions"]=transactions;
    QString reason;
    if(!validate(doc,&reason)) return fail(reason);
    QSaveFile f(filePath()); f.setDirectWriteFallback(false);
    const auto bytes=QJsonDocument(doc).toJson();
    if(!m_lock || bytes.size()>10000000 || !f.open(QIODevice::WriteOnly)||f.write(bytes)!=bytes.size()||!f.commit()) return fail(tr("Could not save. Check free space and folder permissions."));
    if(history) { m_undo.append(m_doc); if(m_undo.size()>30) m_undo.removeFirst(); m_redo.clear(); }
    m_doc=doc; m_error.clear(); emit changed(); emit workspaceCommitted(); return true;
}
bool Backend::saveRecord(const QString &table,const QVariantMap &record) {
    if(!tables().contains(table)) return fail(tr("Unknown record type."));
    auto doc=m_doc; auto list=doc[table].toArray(); auto o=QJsonObject::fromVariantMap(record);
    if(o["id"].toString().isEmpty()) o["id"]=id();
    bool found=false;
    for(qsizetype i=0;i<list.size();++i) if(list[i].toObject()["id"]==o["id"]) {if(!o.contains("createdAt") && list[i].toObject().contains("createdAt")) o["createdAt"]=list[i].toObject()["createdAt"]; list[i]=o; found=true; break;}
    if(!found) {
        if(!o.contains("createdAt")) o["createdAt"]=QDateTime::currentDateTimeUtc().toString(Qt::ISODateWithMs);
        list.append(o);
    }
    doc[table]=list; return commit(doc);
}
bool Backend::removeRecord(const QString &table,const QString &key) {
    if(!tables().contains(table)) return false;
    auto doc=m_doc; auto list=doc[table].toArray();
    for(qsizetype i=0;i<list.size();++i) if(list[i].toObject()["id"].toString()==key) { list.removeAt(i); doc[table]=list; return commit(doc); }
    return fail(tr("Record no longer exists."));
}
bool Backend::completePlan(const QString &planId,const QVariantMap &record) {
    auto doc=m_doc;
    auto plans=doc["plans"].toArray();
    auto transactions=doc["transactions"].toArray();
    for(qsizetype i=0;i<plans.size();++i) {
        auto plan=plans[i].toObject();
        if(plan["id"].toString()!=planId) continue;
        const auto linked=plan["transactionId"].toString();
        for(const auto &v:transactions)
            if(!linked.isEmpty() && v.toObject()["id"].toString()==linked)
                return fail(tr("This planned item already has a recorded transaction."));
        auto actual=QJsonObject::fromVariantMap(record);
        bool accountMatches=false;
        for(const auto &v:doc["accounts"].toArray()) {
            const auto account=v.toObject();
            if(account["id"]==actual["account"] && account["currency"]==plan["currency"]) accountMatches=true;
        }
        if(!accountMatches) return fail(tr("Choose an account in the planned item's currency."));
        if(!actual["id"].toString().isEmpty() || actual["type"]!=plan["type"])
            return fail(tr("Record a new transaction with the planned income or expense type."));
        actual["id"]=id();
        actual["createdAt"]=QDateTime::currentDateTimeUtc().toString(Qt::ISODateWithMs);
        plan["transactionId"]=actual["id"];
        transactions.append(actual);
        plans[i]=plan;
        doc["transactions"]=transactions;
        doc["plans"]=plans;
        // A single atomic save keeps payment creation and plan completion together.
        return commit(doc);
    }
    return fail(tr("Record no longer exists."));
}
bool Backend::payBill(const QString &billId,const QString &accountId) {
    auto doc=m_doc; auto bills=doc["bills"].toArray();
    for(qsizetype i=0;i<bills.size();++i) {
        auto bill=bills[i].toObject();
        if(bill["id"].toString()!=billId) continue;
        bool accountFound=false;
        for(const auto &v:doc["accounts"].toArray()) {auto account=v.toObject(); if(account["id"].toString()==accountId && account["currency"]==bill["currency"]) accountFound=true;}
        if(!accountFound) return fail(tr("Choose an account in the bill's currency."));
        auto transactions=doc["transactions"].toArray();
        transactions.append(QJsonObject{{"id",id()},{"name",bill["name"]},{"amount",bill["amount"]},{"type","expense"},{"account",accountId},{"date",QDate::currentDate().toString(Qt::ISODate)},{"category",bill["category"].toString()},{"tags","bill"},{"createdAt",QDateTime::currentDateTimeUtc().toString(Qt::ISODateWithMs)}});
        doc["transactions"]=transactions;
        if(bill["frequency"]=="once") bills.removeAt(i);
        else {
            auto due=QDate::fromString(bill["date"].toString(),Qt::ISODate);
            do {
                due=bill["frequency"]=="yearly"?due.addYears(1):due.addMonths(1);
                if(!due.isValid()) return fail(tr("The next due date is outside the supported calendar."));
            } while(due<=QDate::currentDate());
            bill["date"]=due.toString(Qt::ISODate); bills[i]=bill;
        }
        doc["bills"]=bills; return commit(doc);
    }
    return fail(tr("Record no longer exists."));
}
void Backend::undo() { if(m_undo.isEmpty()) return; auto prev=m_undo.last(); auto current=m_doc; if(commit(prev,false)) {m_undo.removeLast(); m_redo.append(current); emit changed();} }
void Backend::redo() { if(m_redo.isEmpty()) return; auto next=m_redo.last(); auto current=m_doc; if(commit(next,false)) {m_redo.removeLast(); m_undo.append(current); emit changed();} }
QVariantMap Backend::summary() const {
    qint64 income=0,expense=0,balance=0,plannedIn=0,plannedOut=0,debt=0;
    QMap<QString,QString> currencies;
    QMap<QString,qint64> balances,spending;
    QVariantList trend,budgetRows,accountRows;
    for(const auto &v:m_doc["accounts"].toArray()) {auto o=v.toObject(); auto key=o["id"].toString(); currencies[key]=o["currency"].toString(); balances[key]=o["amount"].toInteger();}
    const auto today=QDate::currentDate().toString(Qt::ISODate);
    for(const auto &v:m_doc["transactions"].toArray()) {
        auto o=v.toObject(); if(o["date"].toString()>today) continue;
        auto account=o["account"].toString(); auto amount=o["amount"].toInteger(); auto type=o["type"].toString();
        balances[account]+=(type=="income"?amount:-amount);
        if(type=="transfer") balances[o["destination"].toString()]+=amount;
        if(currencies[account]!=m_currency||o["date"].toString().left(7)!=m_month) continue;
        if(type=="income") income+=amount;
        if(type=="expense") {expense+=amount; spending[o["category"].toString()]+=amount;}
    }
    for(const auto &v:m_doc["accounts"].toArray()) { auto o=v.toObject(); o["balance"]=balances[o["id"].toString()]; accountRows<<o.toVariantMap(); if(o["currency"]==m_currency) balance+=balances[o["id"].toString()]; }
    for(const auto &v:m_doc["plans"].toArray()) {auto o=v.toObject(); if(o["month"]==m_month&&o["currency"]==m_currency) {if(o["type"]=="income") plannedIn+=o["amount"].toInteger(); else plannedOut+=o["amount"].toInteger();}}
    for(const auto &v:m_doc["debts"].toArray()) {auto o=v.toObject(); if(o["currency"]==m_currency) debt+=o["amount"].toInteger()-o["saved"].toInteger();}
    for(const auto &v:m_doc["budgets"].toArray()) {auto o=v.toObject(); if(o["month"]==m_month&&o["currency"]==m_currency) {o["spent"]=spending[o["category"].toString()]; budgetRows<<o.toVariantMap();}}
    for(int i=5;i>=0;--i) {
        const auto month=QDate::fromString(m_month+"-01",Qt::ISODate).addMonths(-i).toString("yyyy-MM"); qint64 inc=0,exp=0;
        for(const auto &v:m_doc["transactions"].toArray()) {auto o=v.toObject(); if(o["date"].toString()>today||o["date"].toString().left(7)!=month||currencies[o["account"].toString()]!=m_currency) continue; if(o["type"]=="income") inc+=o["amount"].toInteger(); if(o["type"]=="expense") exp+=o["amount"].toInteger();}
        trend<<QVariantMap{{"month",month},{"income",inc},{"expense",exp}};
    }
    QVariantList breakdown;
    for(auto it=spending.begin();it!=spending.end();++it) {QString name=tr("Uncategorized"),color="#b9ccea"; for(const auto &v:m_doc["categories"].toArray()) {auto o=v.toObject(); if(o["id"].toString()==it.key()) {name=o["name"].toString(); color=o["color"].toString();}} breakdown<<QVariantMap{{"name",name},{"amount",it.value()},{"color",color}};}
    return {{"income",income},{"expense",expense},{"balance",balance},{"net",income-expense},{"plannedIncome",plannedIn},{"plannedExpense",plannedOut},{"debt",debt},{"netWorth",balance-debt},{"accounts",accountRows},{"budgets",budgetRows},{"trend",trend},{"breakdown",breakdown}};
}
bool Backend::backup(const QString &path) {
    if(!writeNew(localPath(path),QJsonDocument(m_doc).toJson())) return fail(tr("Cannot create file. Choose a writable path that does not already exist."));
    m_error.clear(); emit changed(); return true;
}
bool Backend::restore(const QString &path) {
    QFile f(localPath(path));
    if(!f.open(QIODevice::ReadOnly)||f.size()>10000000) return fail(tr("Cannot read backup or file exceeds 10 MB."));
    QJsonParseError e; auto doc=QJsonDocument::fromJson(f.readAll(),&e); QString reason;
    if(e.error!=QJsonParseError::NoError||!doc.isObject()||!validate(doc.object(),&reason)) return fail(tr("Invalid backup. No changes were made."));
    // Retain the replaced state on disk as well as in session undo history.
    const QString recovery=m_root+"/recovery-"+id()+".ledger";
    if(!writeNew(recovery,QJsonDocument(m_doc).toJson())) return fail(tr("Could not create a recovery backup."));
    return commit(doc.object());
}
bool Backend::exportCsv(const QString &path) {
    QByteArray bytes="id,name,type,amount,account,destination,category,date,tags\r\n";
    for(const auto &v:m_doc["transactions"].toArray()) {
        auto o=v.toObject(); QStringList row;
        for(const auto &k:QStringList{"id","name","type","amount","account","destination","category","date","tags"}) row<<csv(k=="amount"?QString::number(o[k].toInteger()/100.0,'f',2):o[k].toString());
        bytes+=row.join(',').toUtf8()+"\r\n";
    }
    if(!writeNew(localPath(path),bytes)) return fail(tr("Cannot create file. Choose a writable path that does not already exist."));
    m_error.clear(); emit changed(); return true;
}
bool Backend::importCsv(const QString &path) {
    QFile f(localPath(path));
    if(!f.open(QIODevice::ReadOnly)||f.size()>10000000) return fail(tr("Cannot read CSV or file exceeds 10 MB."));
    const QString text=QString::fromUtf8(f.readAll());
    QList<QStringList> rows; QStringList row; QString cell; bool quoted=false,closed=false;
    for(qsizetype i=0;i<text.size();++i) {
        QChar c=text[i];
        if(quoted) {if(c=='"') {if(i+1<text.size()&&text[i+1]=='"') {cell+='"'; ++i;} else {quoted=false; closed=true;}} else cell+=c;}
        else if(c=='"'&&cell.isEmpty()&&!closed) quoted=true;
        else if(c==','||c=='\n'||c=='\r') { row<<cell; cell.clear(); closed=false; if(c!=',') {if(c=='\r'&&i+1<text.size()&&text[i+1]=='\n') ++i; rows<<row; row.clear();} }
        else {if(closed||c=='"') return fail(tr("Malformed CSV quoting.")); cell+=c;}
    }
    if(quoted) return fail(tr("Malformed CSV quoting."));
    if(!cell.isEmpty()||!row.isEmpty()||closed) {row<<cell; rows<<row;}
    const QStringList header={"id","name","type","amount","account","destination","category","date","tags"};
    if(rows.isEmpty()||rows.takeFirst()!=header) return fail(tr("CSV header does not match Ledger's export format."));
    auto doc=m_doc; auto list=doc["transactions"].toArray(); QSet<QString> existing;
    for(const auto &v:list) existing.insert(v.toObject()["id"].toString());
    for(const auto &r:rows) {
        if(r.size()!=header.size()) return fail(tr("CSV has an incorrect number of columns."));
        if(!QRegularExpression("^[0-9]{1,10}(\\.[0-9]{1,2})?$").match(r[3]).hasMatch()) return fail(tr("CSV amounts must be positive decimal numbers."));
        QJsonObject o;
        for(int i=0;i<header.size();++i) o[header[i]]=r[i];
        o["amount"]=qRound64(r[3].toDouble()*100);
        if(r[0].isEmpty()) o["id"]=id();
        if(existing.contains(o["id"].toString())) return fail(tr("CSV contains a duplicate transaction ID."));
        existing.insert(o["id"].toString()); list.append(o);
    }
    doc["transactions"]=list; return commit(doc);
}

Backend::~Backend() {delete m_sync;m_sync=nullptr;}
QObject *Backend::sync() const {
    if(!m_sync) m_sync=new LocalSync(const_cast<Backend *>(this),const_cast<Backend *>(this));
    return m_sync;
}
bool Backend::beginSync() {
    if(m_syncBusy || !m_lock) return false;
    m_syncBusy=true;return true;
}
void Backend::finishSync(const QJsonObject &document) {
    // The sync worker has already read and validated the document. Adopting an
    // implicitly shared object keeps disk I/O and parsing off the GUI thread.
    if(document.isEmpty()) m_error=tr("Could not reload synced data. Recovery copies are available.");
    else {
        if(m_doc!=document) {m_doc=document;m_undo.clear();m_redo.clear();}
        m_error.clear();
    }
    m_syncBusy=false;emit changed();
}
bool Backend::saveEditedRecord(const QString &table,const QVariantMap &record,const QVariantMap &original) {
    const QString id=original["id"].toString();
    if(!id.isEmpty()) {
        bool matches=false;
        auto clean=[](QVariantMap r) {r.remove("balance");r.remove("spent");return r;};
        for(const auto &v:m_doc[table].toArray()) if(v.toObject()["id"].toString()==id) {
            matches=clean(v.toObject().toVariantMap())==clean(original);break;
        }
        if(!matches) return fail(tr("This record changed on another device. Reopen it to review the latest version."));
    }
    return saveRecord(table,record);
}
