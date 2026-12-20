//
//  MLBridge.mm
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

#import "MLBridge.h"
#include "../Database/MLDatabase.hpp"
#include <memory>
#include <vector>

static std::unique_ptr<ML::Database> gDB;

// ── C++ → ObjC converters ────────────────────────────────────────────────────

static MLClientObject *toObjC(const ML::Client &c) {
    MLClientObject *o   = [MLClientObject new];
    o.clientId          = c.id;
    o.name              = @(c.name.c_str());
    o.city              = @(c.city.c_str());
    o.address           = @(c.address.c_str());
    o.phone             = @(c.phone.c_str());
    o.photoPath         = c.photoPath.empty() ? nil : @(c.photoPath.c_str());
    o.currencySymbol    = @(c.currencySymbol.c_str());
    o.notes             = @(c.notes.c_str());
    o.isArchived        = c.isArchived;
    o.createdAt         = c.createdAt;
    o.totalOwed         = c.totalOwed;
    o.totalPaid         = c.totalPaid;
    o.outstandingBalance = c.outstandingBalance();
    o.lastPaymentAt     = c.lastPaymentAt;
    o.debtAge           = static_cast<MLDebtAge>(c.debtAge);
    return o;
}

static ML::Client fromObjC(MLClientObject *o) {
    ML::Client c;
    c.id             = o.clientId;
    c.name           = o.name.UTF8String;
    c.city           = o.city.UTF8String;
    c.address        = o.address.UTF8String;
    c.phone          = o.phone.UTF8String;
    c.photoPath      = o.photoPath ? o.photoPath.UTF8String : "";
    c.currencySymbol = o.currencySymbol.UTF8String;
    c.notes          = o.notes.UTF8String;
    c.isArchived     = o.isArchived;
    c.createdAt      = o.createdAt;
    return c;
}

static MLTransactionObject *toObjC(const ML::Transaction &t) {
    MLTransactionObject *o = [MLTransactionObject new];
    o.transactionId   = t.id;
    o.clientId        = t.clientId;
    o.categoryId      = t.categoryId.has_value() ? *t.categoryId : 0;
    o.itemDescription = @(t.itemDescription.c_str());
    o.price           = t.price;
    o.quantity        = t.quantity;
    o.photoPath       = (t.photoPath && !t.photoPath->empty()) ? @(t.photoPath->c_str()) : nil;
    o.deliveredAt     = t.deliveredAt;
    o.dueDate         = t.dueDate.has_value() ? *t.dueDate : 0;
    o.createdAt       = t.createdAt;
    return o;
}

static ML::Transaction fromObjC(MLTransactionObject *o) {
    ML::Transaction t;
    t.id              = o.transactionId;
    t.clientId        = o.clientId;
    if (o.categoryId > 0) t.categoryId = o.categoryId;
    t.itemDescription = o.itemDescription.UTF8String;
    t.price           = o.price;
    t.quantity        = o.quantity;
    if (o.photoPath) t.photoPath = o.photoPath.UTF8String;
    t.deliveredAt     = o.deliveredAt;
    if (o.dueDate > 0) t.dueDate = o.dueDate;
    t.createdAt       = o.createdAt;
    return t;
}

static MLPaymentObject *toObjC(const ML::Payment &p) {
    MLPaymentObject *o = [MLPaymentObject new];
    o.paymentId     = p.id;
    o.clientId      = p.clientId;
    o.transactionId = p.transactionId.has_value() ? *p.transactionId : 0;
    o.amount        = p.amount;
    o.note          = @(p.note.c_str());
    o.photoPath     = (p.photoPath && !p.photoPath->empty()) ? @(p.photoPath->c_str()) : nil;
    o.paidAt        = p.paidAt;
    o.isAdjustment  = p.isAdjustment;
    return o;
}

static ML::Payment fromObjC(MLPaymentObject *o) {
    ML::Payment p;
    p.id            = o.paymentId;
    p.clientId      = o.clientId;
    if (o.transactionId > 0) p.transactionId = o.transactionId;
    p.amount        = o.amount;
    p.note          = o.note.UTF8String;
    if (o.photoPath) p.photoPath = o.photoPath.UTF8String;
    p.paidAt        = o.paidAt;
    p.isAdjustment  = o.isAdjustment;
    return p;
}

static MLCategoryObject *toObjC(const ML::Category &cat) {
    MLCategoryObject *o = [MLCategoryObject new];
    o.categoryId = cat.id;
    o.name       = @(cat.name.c_str());
    o.colorHex   = @(cat.colorHex.c_str());
    return o;
}

static ML::Category fromObjC(MLCategoryObject *o) {
    ML::Category cat;
    cat.id       = o.categoryId;
    cat.name     = o.name.UTF8String;
    cat.colorHex = o.colorHex.UTF8String;
    return cat;
}

// ── ObjC model implementations ────────────────────────────────────────────────

@implementation MLClientObject
@end

@implementation MLTransactionObject
- (double)totalValue { return self.price * self.quantity; }
@end

@implementation MLPaymentObject
@end

@implementation MLCategoryObject
@end

@implementation MLCurrencyTotalObject
@end

@implementation MLAnalyticsObject
@end

// ── Bridge implementation ─────────────────────────────────────────────────────

@implementation MLDatabaseBridge

+ (BOOL)openDatabaseAtPath:(NSString *)path {
    try {
        gDB = std::make_unique<ML::Database>(path.UTF8String);
        return gDB->isOpen();
    } catch (const std::exception &e) {
        NSLog(@"[MLBridge] Failed to open: %s", e.what());
        return NO;
    }
}

+ (void)closeDatabase {
    gDB.reset();
}

+ (BOOL)backupDatabaseToPath:(NSString *)path {
    if (!gDB) return NO;
    return gDB->backupTo(path.UTF8String);
}

+ (int64_t)changeCount {
    return gDB ? gDB->changeCount() : 0;
}

+ (NSString *)lastError {
    if (!gDB) return @"Database not open";
    return @(gDB->lastError().c_str());
}

// ── Clients ───────────────────────────────────────────────────────────────────

+ (MLClientObject *)insertClient:(MLClientObject *)client {
    if (!gDB) return nil;
    ML::Client c = fromObjC(client);
    if (!gDB->insertClient(c)) return nil;
    return [self fetchClientById:c.id];
}

+ (BOOL)updateClient:(MLClientObject *)client {
    if (!gDB) return NO;
    ML::Client c = fromObjC(client);
    return gDB->updateClient(c);
}

+ (BOOL)archiveClient:(int64_t)clientId archived:(BOOL)archived {
    if (!gDB) return NO;
    return gDB->archiveClient(clientId, archived);
}

+ (BOOL)deleteClient:(int64_t)clientId {
    if (!gDB) return NO;
    return gDB->deleteClient(clientId);
}

+ (NSArray<MLClientObject *> *)fetchClientsWithName:(NSString *)name
                                               city:(NSString *)city
                                    includeArchived:(BOOL)includeArchived {
    if (!gDB) return @[];
    auto clients = gDB->fetchClients(
        name.UTF8String,
        city.UTF8String,
        includeArchived
    );
    gDB->populateBalances(clients);
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:clients.size()];
    for (const auto &c : clients)
        [result addObject:toObjC(c)];
    return result;
}

+ (MLClientObject *)fetchClientById:(int64_t)clientId {
    if (!gDB) return nil;
    std::vector<ML::Client> vec = { gDB->fetchClient(clientId) };
    if (vec[0].id == 0) return nil;
    gDB->populateBalances(vec);
    return toObjC(vec[0]);
}

// ── Transactions ──────────────────────────────────────────────────────────────

+ (MLTransactionObject *)insertTransaction:(MLTransactionObject *)txn {
    if (!gDB) return nil;
    ML::Transaction t = fromObjC(txn);
    if (!gDB->insertTransaction(t)) return nil;
    txn.transactionId = t.id;
    txn.createdAt     = t.createdAt;
    return txn;
}

+ (BOOL)updateTransaction:(MLTransactionObject *)txn {
    if (!gDB) return NO;
    ML::Transaction t = fromObjC(txn);
    return gDB->updateTransaction(t);
}

+ (BOOL)deleteTransaction:(int64_t)transactionId {
    if (!gDB) return NO;
    return gDB->deleteTransaction(transactionId);
}

+ (NSArray<MLTransactionObject *> *)fetchTransactionsForClient:(int64_t)clientId {
    if (!gDB) return @[];
    auto txns = gDB->fetchTransactions(clientId);
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:txns.size()];
    for (const auto &t : txns)
        [result addObject:toObjC(t)];
    return result;
}

+ (NSArray<MLTransactionObject *> *)fetchTransactionsForCategory:(int64_t)categoryId {
    if (!gDB) return @[];
    auto txns = gDB->fetchTransactionsByCategory(categoryId);
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:txns.size()];
    for (const auto &t : txns)
        [result addObject:toObjC(t)];
    return result;
}

+ (NSArray<MLTransactionObject *> *)fetchOverdueTransactions {
    if (!gDB) return @[];
    auto txns = gDB->fetchOverdueTransactions();
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:txns.size()];
    for (const auto &t : txns)
        [result addObject:toObjC(t)];
    return result;
}

// ── Payments ──────────────────────────────────────────────────────────────────

+ (MLPaymentObject *)insertPayment:(MLPaymentObject *)payment {
    if (!gDB) return nil;
    ML::Payment p = fromObjC(payment);
    if (!gDB->insertPayment(p)) return nil;
    payment.paymentId = p.id;
    payment.paidAt    = p.paidAt;
    return payment;
}

+ (BOOL)deletePayment:(int64_t)paymentId {
    if (!gDB) return NO;
    return gDB->deletePayment(paymentId);
}

+ (NSArray<MLPaymentObject *> *)fetchPaymentsForClient:(int64_t)clientId {
    if (!gDB) return @[];
    auto payments = gDB->fetchPayments(clientId);
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:payments.size()];
    for (const auto &p : payments)
        [result addObject:toObjC(p)];
    return result;
}

// ── Categories ────────────────────────────────────────────────────────────────

+ (MLCategoryObject *)insertCategory:(MLCategoryObject *)category {
    if (!gDB) return nil;
    ML::Category cat = fromObjC(category);
    if (!gDB->insertCategory(cat)) return nil;
    category.categoryId = cat.id;
    return category;
}

+ (BOOL)updateCategory:(MLCategoryObject *)category {
    if (!gDB) return NO;
    ML::Category cat = fromObjC(category);
    return gDB->updateCategory(cat);
}

+ (BOOL)deleteCategory:(int64_t)categoryId {
    if (!gDB) return NO;
    return gDB->deleteCategory(categoryId);
}

+ (NSArray<MLCategoryObject *> *)fetchAllCategories {
    if (!gDB) return @[];
    auto cats = gDB->fetchAllCategories();
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:cats.size()];
    for (const auto &cat : cats)
        [result addObject:toObjC(cat)];
    return result;
}

// ── Analytics ─────────────────────────────────────────────────────────────────

+ (MLAnalyticsObject *)fetchAnalytics {
    MLAnalyticsObject *o = [MLAnalyticsObject new];
    if (!gDB) return o;
    o.totalOutstanding   = gDB->totalOutstandingAllClients();
    o.collectedThisMonth = gDB->totalCollectedThisMonth();
    o.overdueCount       = gDB->countOverdueAccounts();
    return o;
}

+ (NSArray<MLCurrencyTotalObject *> *)fetchCurrencyTotals {
    if (!gDB) return @[];
    auto totals = gDB->analyticsByCurrency();
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:totals.size()];
    for (const auto &t : totals) {
        MLCurrencyTotalObject *o = [MLCurrencyTotalObject new];
        o.symbol             = @(t.symbol.c_str());
        o.outstanding        = t.outstanding;
        o.collectedThisMonth = t.collectedThisMonth;
        [result addObject:o];
    }
    return result;
}

@end
