//
//  MLBridge.h
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//
#import <Foundation/Foundation.h> //import apple's foundation frameworl(for NS..)

NS_ASSUME_NONNULL_BEGIN//asummes no pinter is NIL unless explicitly stated

//Client payment status (mirrors ML::DebtAge). Based on the last real payment
//while the client owes money.
typedef NS_ENUM(NSInteger, MLDebtAge) {
    MLDebtAgeCurrent  = 0,   // paid within 7 days (or owes nothing) = green
    MLDebtAgeWarning  = 1,   // last payment 8–14 days ago           = yellow
    MLDebtAgeOverdue  = 2    // last payment more than 14 days ago   = red
};

//Model objects exposed to Swift
@interface MLClientObject : NSObject //@interface begins a class def(ex.MLClient is class and NSObject ing=herits from it)
@property (nonatomic) int64_t      clientId; //nonatomic = dont make acess thread safe(getter & setters dont use locks-> it faster)
@property (nonatomic, copy) NSString *name; //copy makes a copy of the string instead of sharing it
@property (nonatomic, copy) NSString *city;
@property (nonatomic, copy) NSString *address;
@property (nonatomic, copy) NSString *phone;
@property (nonatomic, copy, nullable) NSString *photoPath;
@property (nonatomic, copy) NSString *currencySymbol;
@property (nonatomic, copy) NSString *notes;
@property (nonatomic) BOOL          isArchived;
@property (nonatomic) int64_t       createdAt;

// Computed balance fields
@property (nonatomic) double        totalOwed;
@property (nonatomic) double        totalPaid;
@property (nonatomic) double        outstandingBalance;
@property (nonatomic) int64_t       lastPaymentAt;  // Unix seconds of the latest real payment, 0 = never paid
@property (nonatomic) MLDebtAge     debtAge;        // payment status (green/yellow/red)
@end

@interface MLTransactionObject : NSObject
@property (nonatomic) int64_t      transactionId;
@property (nonatomic) int64_t      clientId;
@property (nonatomic) int64_t      categoryId;   // 0 = none
@property (nonatomic, copy) NSString *itemDescription;
@property (nonatomic) double        price;
@property (nonatomic) int           quantity;
@property (nonatomic, copy, nullable) NSString *photoPath;
@property (nonatomic) int64_t       deliveredAt;
@property (nonatomic) int64_t       dueDate;      // 0 = none
@property (nonatomic) int64_t       createdAt;
@property (nonatomic, readonly) double totalValue;
@end

@interface MLPaymentObject : NSObject
@property (nonatomic) int64_t      paymentId;
@property (nonatomic) int64_t      clientId;
@property (nonatomic) int64_t      transactionId; // 0 = none
@property (nonatomic) double       amount;
@property (nonatomic, copy) NSString *note;
@property (nonatomic, copy, nullable) NSString *photoPath;
@property (nonatomic) int64_t      paidAt;
@property (nonatomic) BOOL         isAdjustment; // manual balance correction, not money received
@end

@interface MLCategoryObject : NSObject
@property (nonatomic) int64_t      categoryId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *colorHex;
@end

//Totals for one currency symbol (a merchant may serve clients in several currencies)
@interface MLCurrencyTotalObject : NSObject
@property (nonatomic, copy) NSString *symbol;
@property (nonatomic) double outstanding;        // active clients, positive balances only
@property (nonatomic) double collectedThisMonth; // real payments only, corrections excluded
@end

//Analytics snapshot
@interface MLAnalyticsObject : NSObject
@property (nonatomic) double totalOutstanding;
@property (nonatomic) double collectedThisMonth;
@property (nonatomic) int    overdueCount;
@end

//The main bridge class
@interface MLDatabaseBridge : NSObject

//Call once on app launch with the path to your SQLite file.
//Returns YES on success.
+ (BOOL)openDatabaseAtPath:(NSString *)path; //+ means class(static)method(ex. static bool open.., static func open..)

//Closes the database (used before restoring a backup). All other calls then
//return nil/NO/[] until openDatabaseAtPath: succeeds again.
+ (void)closeDatabase;

//Writes a full, consistent copy of the database to `path`. Returns YES on success.
+ (BOOL)backupDatabaseToPath:(NSString *)path;
// Goes up every time something is saved; used by the automatic backup.
+ (int64_t)changeCount;

//Returns the last error string if any operation fails.
+ (NSString *)lastError;

//Clients
+ (nullable MLClientObject *)insertClient:(MLClientObject *)client;
+ (BOOL)updateClient:(MLClientObject *)client;
+ (BOOL)archiveClient:(int64_t)clientId archived:(BOOL)archived;
+ (BOOL)deleteClient:(int64_t)clientId;

///lPass empty strings to skip that filter. Set includeArchived=YES to show archived.
+ (NSArray<MLClientObject *> *)fetchClientsWithName:(NSString *)name
                                               city:(NSString *)city
                                    includeArchived:(BOOL)includeArchived;

+ (nullable MLClientObject *)fetchClientById:(int64_t)clientId;

//Transactions
+ (nullable MLTransactionObject *)insertTransaction:(MLTransactionObject *)txn;
+ (BOOL)updateTransaction:(MLTransactionObject *)txn;
+ (BOOL)deleteTransaction:(int64_t)transactionId;
+ (NSArray<MLTransactionObject *> *)fetchTransactionsForClient:(int64_t)clientId;
+ (NSArray<MLTransactionObject *> *)fetchTransactionsForCategory:(int64_t)categoryId;
+ (NSArray<MLTransactionObject *> *)fetchOverdueTransactions;

//Payments
+ (nullable MLPaymentObject *)insertPayment:(MLPaymentObject *)payment;
+ (BOOL)deletePayment:(int64_t)paymentId;
+ (NSArray<MLPaymentObject *> *)fetchPaymentsForClient:(int64_t)clientId;

//Categories
+ (nullable MLCategoryObject *)insertCategory:(MLCategoryObject *)category;
+ (BOOL)updateCategory:(MLCategoryObject *)category;
+ (BOOL)deleteCategory:(int64_t)categoryId;
+ (NSArray<MLCategoryObject *> *)fetchAllCategories;

//Analytics
+ (MLAnalyticsObject *)fetchAnalytics;
+ (NSArray<MLCurrencyTotalObject *> *)fetchCurrencyTotals;

@end

NS_ASSUME_NONNULL_END
