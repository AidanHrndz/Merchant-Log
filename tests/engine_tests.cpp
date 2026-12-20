#include "MLDatabase.hpp"
#include <sqlite3.h>
#include <cstdio>
#include <cmath>
#include <ctime>
#include <cstdlib>
#include <string>
#include <vector>
using namespace ML;
static int fails=0, checks=0;
#define CHECK(cond,msg) do{ ++checks; if(!(cond)){ ++fails; printf("  FAIL: %s\n",msg);} else printf("  ok:   %s\n",msg);}while(0)
static bool near(double a,double b){ return std::fabs(a-b)<0.005; }
static int64_t daysAgo(int d){ return (int64_t)std::time(nullptr)-(int64_t)d*86400; }
static void wipe(const char*p){ for(auto s:{"","-wal","-shm"}) std::remove((std::string(p)+s).c_str()); }
static Client mk(Database&db,const char*n,const char*cur="$"){ Client c; c.name=n; c.currencySymbol=cur; db.insertClient(c); return c; }
static Transaction tx(Database&db,int64_t cid,double price,int delivered,int dueDaysAgo=-9999){
    Transaction t; t.clientId=cid; t.itemDescription="item"; t.price=price; t.quantity=1; t.deliveredAt=daysAgo(delivered);
    if(dueDaysAgo!=-9999) t.dueDate=daysAgo(dueDaysAgo); db.insertTransaction(t); return t; }
static void pay(Database&db,int64_t cid,double amt,bool adj=false,const char*note=""){
    Payment p; p.clientId=cid; p.amount=amt; p.isAdjustment=adj; p.note=note; p.paidAt=daysAgo(1); db.insertPayment(p); }
static void payAgo(Database&db,int64_t cid,double amt,int days,bool adj=false){
    Payment p; p.clientId=cid; p.amount=amt; p.isAdjustment=adj; p.paidAt=daysAgo(days); db.insertPayment(p); }
static Client load(Database&db,int64_t id){ std::vector<Client> v{db.fetchClient(id)}; db.populateBalances(v); return v[0]; }

int main(){
    printf("1. Fully paid old debt is not flagged\n");
    { wipe("/tmp/ml_t1"); Database db("/tmp/ml_t1"); auto c=mk(db,"A"); tx(db,c.id,100,90,60); pay(db,c.id,100);
      auto r=load(db,c.id); CHECK(near(r.outstandingBalance(),0),"balance 0"); CHECK(r.debtAge==DebtAge::Current,"owes nothing -> green");
      CHECK(db.countOverdueAccounts()==0,"overdue count 0 (was 1)"); }

    printf("2. FIFO: payment covers the oldest transaction first\n");
    { wipe("/tmp/ml_t2"); Database db("/tmp/ml_t2"); auto c=mk(db,"B"); tx(db,c.id,100,90); tx(db,c.id,50,10); pay(db,c.id,120);
      auto r=load(db,c.id); CHECK(near(r.outstandingBalance(),30),"balance 30");
      CHECK(r.oldestUnpaidAt>daysAgo(11),"90-day txn is covered first; oldest unpaid is the 10-day one");
      CHECK(r.debtAge==DebtAge::Current,"paid yesterday -> green"); }

    printf("3. Partly paid old debt: still the oldest unpaid, but status follows last payment\n");
    { wipe("/tmp/ml_t3"); Database db("/tmp/ml_t3"); auto c=mk(db,"C"); tx(db,c.id,100,90); tx(db,c.id,50,10); pay(db,c.id,60);
      auto r=load(db,c.id); CHECK(near(r.outstandingBalance(),90),"balance 90"); CHECK(r.oldestUnpaidAt<daysAgo(89),"oldest txn only partly paid -> still the oldest unpaid");
      CHECK(r.debtAge==DebtAge::Current,"but they paid yesterday -> green (status follows last payment)"); }

    printf("4. Never paid: measured from when they started owing\n");
    { wipe("/tmp/ml_t4"); Database db("/tmp/ml_t4"); auto c=mk(db,"D"); tx(db,c.id,100,45); auto r=load(db,c.id);
      CHECK(r.debtAge==DebtAge::Overdue,"owes for 45 days, never paid -> red"); }

    printf("5. Overpayment\n");
    { wipe("/tmp/ml_t5"); Database db("/tmp/ml_t5"); auto c=mk(db,"E"); tx(db,c.id,100,90); pay(db,c.id,150);
      auto r=load(db,c.id); CHECK(near(r.outstandingBalance(),-50),"balance -50"); CHECK(r.debtAge==DebtAge::Current,"Current");
      CHECK(db.analyticsByCurrency().empty()||near(db.analyticsByCurrency()[0].outstanding,0),"credit not counted as money owed to merchant"); }

    printf("6. Adjustments change balance but are not 'collected'\n");
    { wipe("/tmp/ml_t6"); Database db("/tmp/ml_t6"); auto c=mk(db,"F"); tx(db,c.id,200,5); pay(db,c.id,100); pay(db,c.id,-20,true,"Balance correction"); pay(db,c.id,10,true,"Balance correction");
      auto r=load(db,c.id); CHECK(near(r.outstandingBalance(),110),"balance 200-100+20-10 = 110");
      CHECK(near(db.totalCollectedThisMonth(),100),"collected = 100 only (was 90)");
      bool saw=false; for(auto&p:db.fetchPayments(c.id)) if(p.isAdjustment) saw=true; CHECK(saw,"isAdjustment round-trips through fetchPayments"); }

    printf("7. Overdue count: needs balance AND past-due unpaid txn, active clients only\n");
    { wipe("/tmp/ml_t7"); Database db("/tmp/ml_t7");
      auto a=mk(db,"owes-pastdue"); tx(db,a.id,100,40,5);                  // counts
      auto b=mk(db,"owes-future");  tx(db,b.id,100,3,-10);                 // due in 10 days: no
      auto c=mk(db,"paid");         tx(db,c.id,100,40,5); pay(db,c.id,100);// paid: no
      auto d=mk(db,"archived");     tx(db,d.id,100,40,5); db.archiveClient(d.id,true); // archived: no
      auto e=mk(db,"no-due-date");  tx(db,e.id,100,40);                    // no due date: no
      CHECK(db.countOverdueAccounts()==1,"exactly 1 overdue account"); }

    printf("8. Per-currency totals; archived excluded from outstanding but not from collected\n");
    { wipe("/tmp/ml_t8"); Database db("/tmp/ml_t8");
      auto u=mk(db,"us","$");  tx(db,u.id,100,5); tx(db,u.id,50,5); pay(db,u.id,30);
      auto m=mk(db,"mx","MX$"); tx(db,m.id,500,5);
      auto z=mk(db,"arch","$"); tx(db,z.id,999,5); pay(db,z.id,25); db.archiveClient(z.id,true);
      auto t=db.analyticsByCurrency(); double usOut=-1,usCol=-1,mxOut=-1; 
      for(auto&x:t){ if(x.symbol=="$"){usOut=x.outstanding;usCol=x.collectedThisMonth;} if(x.symbol=="MX$") mxOut=x.outstanding; }
      CHECK(t.size()==2,"two currencies"); CHECK(near(usOut,120),"$ outstanding 120 (archived client's 974 excluded)");
      CHECK(near(usCol,55),"$ collected 55 (30 active + 25 archived)"); CHECK(near(mxOut,500),"MX$ outstanding 500, not mixed into $"); }

    printf("9. Owing only through a manual 'add to balance' correction\n");
    { wipe("/tmp/ml_t9"); Database db("/tmp/ml_t9"); auto c=mk(db,"G"); Payment p; p.clientId=c.id; p.amount=-75; p.isAdjustment=true; p.paidAt=daysAgo(70); db.insertPayment(p);
      auto r=load(db,c.id); CHECK(near(r.outstandingBalance(),75),"balance 75"); CHECK(r.debtAge==DebtAge::Overdue,"never paid anything, owes since correction 70d ago -> red"); }

    printf("10. Migration v1 -> v2 on a database shaped like the one already on a phone\n");
    { wipe("/tmp/ml_v1.sqlite");
      { sqlite3* h; sqlite3_open("/tmp/ml_v1.sqlite",&h);
        const char* ddl =
          "CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL);"
          "INSERT INTO meta VALUES('schema_version','1');"
          "CREATE TABLE clients(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,city TEXT NOT NULL DEFAULT '',"
          " address TEXT NOT NULL DEFAULT '',phone TEXT NOT NULL DEFAULT '',photo_path TEXT,currency_symbol TEXT NOT NULL DEFAULT '$',"
          " notes TEXT NOT NULL DEFAULT '',is_archived INTEGER NOT NULL DEFAULT 0,created_at INTEGER NOT NULL);"
          "CREATE TABLE payments(id INTEGER PRIMARY KEY AUTOINCREMENT,client_id INTEGER NOT NULL,transaction_id INTEGER,"
          " amount REAL NOT NULL DEFAULT 0.0,note TEXT NOT NULL DEFAULT '',photo_path TEXT,paid_at INTEGER NOT NULL);"
          "INSERT INTO clients(name,created_at) VALUES('Legacy',1);"
          "INSERT INTO payments(client_id,amount,note,paid_at) VALUES(1,40,'Cash',1),(1,-15,'oops',1),(1,5,'Balance correction',1);";
        char* err=nullptr; int rc=sqlite3_exec(h,ddl,0,0,&err); CHECK(rc==SQLITE_OK,"v1 fixture created"); sqlite3_close(h); }
      { Database db("/tmp/ml_v1.sqlite");
        auto cl=db.fetchClients("","",false); CHECK(cl.size()==1,"legacy client survived");
        auto ps=db.fetchPayments(cl[0].id); CHECK(ps.size()==3,"legacy payments survived");
        int adj=0,real=0; bool cashReal=false;
        for(auto&p:ps){ if(p.isAdjustment) ++adj; else ++real; if(p.note=="Cash"&&!p.isAdjustment) cashReal=true; }
        CHECK(adj==2&&real==1&&cashReal,"backfill: negative + 'Balance correction' flagged, 'Cash' payment kept real"); }
      { Database db("/tmp/ml_v1.sqlite"); CHECK(db.isOpen(),"reopen after migration is a no-op"); }
      sqlite3* h; sqlite3_open("/tmp/ml_v1.sqlite",&h); sqlite3_stmt*st; sqlite3_prepare_v2(h,"SELECT value FROM meta WHERE key='schema_version';",-1,&st,0);
      sqlite3_step(st); CHECK(std::string((const char*)sqlite3_column_text(st,0))=="2","schema_version == 2"); sqlite3_finalize(st); sqlite3_close(h); }

    printf("11. Backup produces a complete, independent copy\n");
    { wipe("/tmp/ml_src"); wipe("/tmp/ml_bak.sqlite"); Database db("/tmp/ml_src"); auto c=mk(db,"Backed up","$"); tx(db,c.id,80,3); pay(db,c.id,30);
      CHECK(db.backupTo("/tmp/ml_bak.sqlite"),"backupTo succeeds");
      CHECK(db.backupTo("/tmp/ml_bak.sqlite"),"backing up over an existing file also succeeds");
      Database copy("/tmp/ml_bak.sqlite"); auto cl=copy.fetchClients("","",false);
      CHECK(cl.size()==1&&cl[0].name=="Backed up","client present in the copy");
      std::vector<Client> v{copy.fetchClient(cl[0].id)}; copy.populateBalances(v); CHECK(near(v[0].outstandingBalance(),50),"balance 50 in the copy");
      Client extra=mk(db,"Added after backup"); (void)extra; CHECK(copy.fetchClients("","",false).size()==1,"copy is independent of later changes"); }


    printf("12. Status follows the LAST PAYMENT: <=7d green, 8-14d yellow, >14d red\n");
    { wipe("/tmp/ml_t12"); Database db("/tmp/ml_t12");
      auto st=[&](const char*n,int paidDaysAgo)->DebtAge{ auto c=mk(db,n); tx(db,c.id,500,200); payAgo(db,c.id,10,paidDaysAgo); return load(db,c.id).debtAge; };
      CHECK(st("a",0)==DebtAge::Current,"paid today -> green");
      CHECK(st("b",7)==DebtAge::Current,"7 days ago -> green (boundary)");
      CHECK(st("c",8)==DebtAge::Warning,"8 days ago -> yellow (boundary)");
      CHECK(st("d",14)==DebtAge::Warning,"14 days ago -> yellow (boundary)");
      CHECK(st("e",15)==DebtAge::Overdue,"15 days ago -> red (boundary)");
      CHECK(st("f",90)==DebtAge::Overdue,"90 days ago -> red");
      { auto c=mk(db,"g"); tx(db,c.id,500,200); payAgo(db,c.id,10,3); payAgo(db,c.id,10,20);
        auto r=load(db,c.id); CHECK(r.debtAge==DebtAge::Current,"newest payment wins over older ones");
        CHECK(std::llabs(r.lastPaymentAt-daysAgo(3))<5,"lastPaymentAt is the newest real payment"); } }

    printf("13. Status edge cases\n");
    { wipe("/tmp/ml_t13"); Database db("/tmp/ml_t13");
      { auto c=mk(db,"settled"); tx(db,c.id,100,100); payAgo(db,c.id,100,60);
        CHECK(load(db,c.id).debtAge==DebtAge::Current,"owes nothing, last paid 60d ago -> green, not chased"); }
      { auto c=mk(db,"credit"); tx(db,c.id,100,100); payAgo(db,c.id,150,60);
        CHECK(load(db,c.id).debtAge==DebtAge::Current,"overpaid -> green"); }
      { auto c=mk(db,"fresh"); tx(db,c.id,100,3);
        CHECK(load(db,c.id).debtAge==DebtAge::Current,"never paid, owes since 3 days -> green"); }
      { auto c=mk(db,"waiting"); tx(db,c.id,100,10);
        CHECK(load(db,c.id).debtAge==DebtAge::Warning,"never paid, owes since 10 days -> yellow"); }
      { auto c=mk(db,"adjusted"); tx(db,c.id,500,100); payAgo(db,c.id,10,20); payAgo(db,c.id,-5,1,true);
        auto r=load(db,c.id);
        CHECK(r.debtAge==DebtAge::Overdue,"a balance correction yesterday does not count as a payment -> still red");
        CHECK(std::llabs(r.lastPaymentAt-daysAgo(20))<5,"lastPaymentAt ignores corrections"); }
      { auto c=mk(db,"refund-like"); tx(db,c.id,500,100); payAgo(db,c.id,-30,1);
        CHECK(load(db,c.id).lastPaymentAt==0,"a negative non-adjustment amount is not a payment"); } }

    printf("14. changeCount goes up when data is saved\n");
    { wipe("/tmp/ml_t14"); Database db("/tmp/ml_t14"); int64_t before=db.changeCount(); mk(db,"x");
      CHECK(db.changeCount()>before,"saving a client bumps changeCount");
      int64_t mid=db.changeCount(); (void)db.fetchClients("","",false);
      CHECK(db.changeCount()==mid,"reading does not"); }

    printf("\n%d checks, %d failed\n",checks,fails); return fails?1:0;
}
