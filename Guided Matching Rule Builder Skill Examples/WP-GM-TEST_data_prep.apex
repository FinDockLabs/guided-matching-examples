// =====================================================================================
// WP-GM-TEST: test data for the example bank statement GuidedMatchingRulesetSkill_Test_camt053.xml
//
// SETUP creates the payers, payment profiles, mandates, installments and payments that the
// 22 statement entries refer to. CLEANUP removes them again. SETUP always cleans up first,
// so you can run it again at any time to reset the data.
// The script creates NO target and NO Guided Matching setup or rules.
//
// Run:   sf apex run -o <org alias> -f WP-GM-TEST_data_prep.apex
// Then:  read the lines that start with ### in the output.
// Everything runs in one transaction: if a check or an insert fails, nothing is saved.
// =====================================================================================

// ---- Settings: change these -----------------------------------------------------------
String  MODE        = 'SETUP';   // 'SETUP'   = remove earlier test data, then create it fresh
                                 // 'CLEANUP' = remove the test data only
Boolean DRY_RUN     = false;     // true = run everything and report, then roll back (nothing is saved)
Boolean REMOVE_STATEMENT_IMPORTS = true;  // cleanup also deletes every transaction set (with its
                                          // transactions) for statement account NL13TEST0123456789
String  SEPA_TARGET = null;      // SEPA target for the 3 direct debit mandates; null = the first SEPA target found

// ---- Test data: don't change (it must match the bank statement) ----------------------
String TAG = 'WP-GM-TEST';
String STMT_IBAN = 'NL13TEST0123456789';
// Payers: first name ('' = organisation), last name or organisation name, IBAN
List<List<String>> PAYERS = new List<List<String>>{
  new List<String>{'Emma','Clarke','NL24TEST1000000001'},   new List<String>{'Lucas','Moreau','NL94TEST1000000002'},
  new List<String>{'Sofia','Rossi','NL67TEST1000000003'},   new List<String>{'Daniel','Okafor','NL40TEST1000000004'},
  new List<String>{'','Green Valley Foundation','NL13TEST1000000005'}, new List<String>{'Mia','Schneider','NL83TEST1000000006'},
  new List<String>{'Carlos','Mendes','NL56TEST1000000007'}, new List<String>{'Aisha','Rahman','NL29TEST1000000008'},
  new List<String>{'Liam','O\'Connor','NL02TEST1000000009'}, new List<String>{'Yuki','Tanaka','NL72TEST1000000010'},
  new List<String>{'Noah','Lindqvist','NL45TEST1000000011'}, new List<String>{'Priya','Nair','NL18TEST1000000012'}};
// Installments: statement entry, payer, amount (EUR), payment reference / end-to-end id,
// BT = bank transfer or DD = SEPA direct debit, OPEN or COLLECTED
List<List<String>> INST = new List<List<String>>{
  new List<String>{'01','Clarke','25.00','FD-2026-000101','BT','OPEN'},
  new List<String>{'16','Clarke','25.00','FD-2026-000116','BT','OPEN'},
  new List<String>{'02','Moreau','10.00','FD-2026-000102','BT','OPEN'},
  new List<String>{'17','Moreau','10.00','FD-2026-000117','BT','OPEN'},
  new List<String>{'03','Rossi','50.00','FD-2026-000103','BT','OPEN'},
  new List<String>{'18','Rossi','25.00','FD-2026-000118','BT','COLLECTED'},
  new List<String>{'04','Okafor','15.00','FD-2026-000104','BT','OPEN'},
  new List<String>{'20','Okafor','15.00','FD-DD-2026-000202','DD','COLLECTED'},
  new List<String>{'05','Green Valley Foundation','100.00','FD-2026-000105','BT','OPEN'},
  new List<String>{'06','Schneider','20.00','FD-2026-000106','BT','OPEN'},
  new List<String>{'21','Schneider','20.00','FD-DD-2026-000203','DD','COLLECTED'},
  new List<String>{'07','Mendes','35.00','FD-2026-000107','BT','OPEN'},
  new List<String>{'08','Rahman','12.50','FD-2026-000108','BT','OPEN'},
  new List<String>{'19','Rahman','12.50','FD-DD-2026-000201','DD','COLLECTED'},
  new List<String>{'09','O\'Connor','40.00','FD-2026-000109','BT','OPEN'}};
// Payers in the statement who must NOT exist in the org (unknown-payer test cases)
Set<String> UNKNOWN_IBANS = new Set<String>{'NL88TEST1000000013','NL61TEST1000000014','NL34TEST1000000015'};
Set<String> UNKNOWN_NAMES = new Set<String>{'Mateo Garcia','Northwind Events Ltd','Anna Kowalski'};
String UNUSED_REF = 'FD-2026-999999';   // must match no installment
Date OPEN_DUE = Date.newInstance(2026,12,1), COLLECTED_DUE = Date.newInstance(2026,11,1), SIGNED = Date.newInstance(2026,10,1);

// =====================================================================================
Savepoint sp = Database.setSavepoint();
Boolean PERSON_ACCOUNTS = Schema.SObjectType.Account.fields.getMap().containsKey('ispersonaccount');
Boolean MULTI_CURRENCY = Schema.SObjectType.cpm__Installment__c.fields.getMap().containsKey('currencyisocode');
if (MODE != 'SETUP' && MODE != 'CLEANUP') throw new IllegalArgumentException('MODE must be SETUP or CLEANUP');
System.debug('### ' + MODE + (DRY_RUN ? ' (DRY RUN: everything is rolled back at the end)' : '')
  + ' | person accounts: ' + PERSON_ACCOUNTS + ' | multi-currency: ' + MULTI_CURRENCY);

// ---- Cleanup (both modes) ------------------------------------------------------------
Set<String> ibans = new Set<String>(UNKNOWN_IBANS);
Set<String> names = new Set<String>();
for (List<String> p : PAYERS) { ibans.add(p[2]); names.add((p[0] == '' ? '' : p[0] + ' ') + p[1]); }
List<cpm__Payment_Profile__c> oldPP = [SELECT Id, cpm__Account__c, cpm__Contact__c FROM cpm__Payment_Profile__c WHERE cpm__IBAN__c IN :ibans];
Set<Id> ppIds = new Map<Id, cpm__Payment_Profile__c>(oldPP).keySet();
Set<Id> ppAcc = new Set<Id>(), ppCon = new Set<Id>();
for (cpm__Payment_Profile__c p : oldPP) {
  if (p.cpm__Account__c != null) ppAcc.add(p.cpm__Account__c);
  if (p.cpm__Contact__c != null) ppCon.add(p.cpm__Contact__c);
}
// Only accounts and contacts this script created (Description = WP-GM-TEST) are deleted
List<Account> oldAcc = new List<Account>();
for (Account a : [SELECT Id, Description FROM Account WHERE Name IN :names OR Id IN :ppAcc]) if (a.Description == TAG) oldAcc.add(a);
Set<Id> accIds = new Map<Id, Account>(oldAcc).keySet();
List<Contact> oldCon = new List<Contact>();
Set<Id> conIds = new Set<Id>();
for (Contact c : [SELECT Id, AccountId, Description FROM Contact WHERE AccountId IN :accIds OR Name IN :names OR Id IN :ppCon]) {
  if (accIds.contains(c.AccountId)) conIds.add(c.Id);                     // deleted together with its account
  else if (c.Description == TAG) { conIds.add(c.Id); oldCon.add(c); }
}
// Installments and payments: the tagged ones, plus any that Guided Matching created for the test payers
List<cpm__Installment__c> oldIns = [SELECT Id FROM cpm__Installment__c WHERE cpm__Custom_1__c LIKE 'WP-GM-TEST%'
  OR cpm__Account__c IN :accIds OR cpm__Contact__c IN :conIds OR cpm__Payment_Profile__c IN :ppIds];
List<cpm__Payment__c> oldPay = [SELECT Id FROM cpm__Payment__c WHERE cpm__Installment__c IN :oldIns
  OR cpm__Account__c IN :accIds OR cpm__Contact__c IN :conIds OR cpm__Payment_Profile__c IN :ppIds];
List<cpm__Recurring_Payment__c> oldRec = [SELECT Id FROM cpm__Recurring_Payment__c WHERE cpm__Account__c IN :accIds
  OR cpm__Contact__c IN :conIds OR cpm__Payment_Profile__c IN :ppIds];
List<cpm__Mandate__c> oldMd = [SELECT Id FROM cpm__Mandate__c WHERE cpm__Payment_Profile__c IN :ppIds];
List<cpm__Transaction_Set__c> oldTs = new List<cpm__Transaction_Set__c>();
List<cpm__Transaction__c> oldTr = new List<cpm__Transaction__c>();
if (REMOVE_STATEMENT_IMPORTS) {
  oldTs = [SELECT Id FROM cpm__Transaction_Set__c WHERE cpm__IBAN__c = :STMT_IBAN];
  oldTr = [SELECT Id FROM cpm__Transaction__c WHERE cpm__Transaction_set__c IN :oldTs];
}
delete oldTr; delete oldTs; delete oldPay; delete oldIns; delete oldRec; delete oldMd; delete oldPP; delete oldCon; delete oldAcc;
System.debug('### Removed: transactions ' + oldTr.size() + ', transaction sets ' + oldTs.size() + ', payments ' + oldPay.size()
  + ', installments ' + oldIns.size() + ', recurring payments ' + oldRec.size() + ', mandates ' + oldMd.size()
  + ', payment profiles ' + oldPP.size() + ', contacts ' + oldCon.size() + ', accounts ' + oldAcc.size()
  + (PERSON_ACCOUNTS ? ' (person accounts take their contact with them)' : ''));

// ---- Setup ---------------------------------------------------------------------------
if (MODE == 'SETUP') {
  List<String> problems = new List<String>(), warnings = new List<String>();
  // Payment methods
  Map<String, Boolean> methods = new Map<String, Boolean>();
  for (cpm__Payment_Method__c m : [SELECT Name, cpm__IsActive__c FROM cpm__Payment_Method__c
      WHERE Name IN ('PaymentHub-SEPA-Bank Transfer', 'PaymentHub-SEPA-Direct Debit')]) methods.put(m.Name, m.cpm__IsActive__c);
  for (String n : new List<String>{'PaymentHub-SEPA-Bank Transfer', 'PaymentHub-SEPA-Direct Debit'})
    if (methods.get(n) != true) problems.add('Payment method ' + n + ' is not active. Activate it in FinDock Setup (SEPA > Payment Methods).');
  // Currency
  if (MULTI_CURRENCY) {
    if (Database.query('SELECT Id FROM CurrencyType WHERE IsoCode = \'EUR\' AND IsActive = true').isEmpty())
      problems.add('EUR is not an active currency in this org.');
  } else if (UserInfo.getDefaultCurrency() != 'EUR') {
    warnings.add('The org currency is ' + UserInfo.getDefaultCurrency() + ', not EUR; amounts are created in ' + UserInfo.getDefaultCurrency() + '.');
  }
  // Source connector
  List<cpm__Setup_Record__c> src = [SELECT Name FROM cpm__Setup_Record__c WHERE cpm__Category__c = 'Source'
    AND cpm__IsDefault__c = true AND cpm__IsActive__c = true];
  if (src.isEmpty() || src[0].Name != 'PaymentHub')
    warnings.add('The default source connector is ' + (src.isEmpty() ? 'not set' : src[0].Name)
      + '. This data was designed for FinDock Standalone (PaymentHub) and was not tested with other connectors.');
  // Record types
  Map<String, Id> rts = new Map<String, Id>();
  for (RecordType r : [SELECT Id, SobjectType, DeveloperName FROM RecordType WHERE IsActive = true
      AND SobjectType IN ('cpm__Payment_Profile__c', 'cpm__Installment__c')]) rts.put(r.SobjectType + '.' + r.DeveloperName, r.Id);
  if (!rts.containsKey('cpm__Payment_Profile__c.IBAN')) problems.add('Payment profile record type IBAN is missing or inactive.');
  Id personRT, businessRT;
  if (PERSON_ACCOUNTS) {
    for (SObject r : Database.query('SELECT Id, DeveloperName, IsPersonType FROM RecordType WHERE SobjectType = \'Account\' AND IsActive = true ORDER BY DeveloperName')) {
      Boolean isPerson = (Boolean) r.get('IsPersonType');
      String dev = (String) r.get('DeveloperName');
      if (isPerson && (personRT == null || dev == 'PersonAccount')) personRT = r.Id;
      if (!isPerson && dev == 'Business_Account') businessRT = r.Id;
    }
    if (personRT == null) problems.add('Person accounts are enabled, but there is no active person account record type.');
  }
  // SEPA target for the direct debit mandates (optional)
  Set<String> targetValues = new Set<String>();
  for (Schema.PicklistEntry e : cpm__Mandate__c.cpm__Target__c.getDescribe().getPicklistValues()) if (e.isActive()) targetValues.add(e.getValue());
  String target = SEPA_TARGET;
  if (target == null) {
    for (cpm__Targets__c t : [SELECT Name FROM cpm__Targets__c WHERE cpm__Global_Target__c = 'PaymentHub-SEPA' ORDER BY Name])
      if (targetValues.contains(t.Name)) { target = t.Name; break; }
    if (target == null) warnings.add('No SEPA target found in the target picklist: the mandates and direct debit installments get no target.');
  } else if (!targetValues.contains(target)) {
    problems.add('SEPA_TARGET "' + target + '" is not a value of the target picklist (run a FinDock Deploy, or check the name).');
  }
  // The statement references must be free, and FD-2026-999999 must not exist
  Set<String> refs = new Set<String>{UNUSED_REF};
  for (List<String> r : INST) refs.add(r[3]);
  for (cpm__Installment__c i : [SELECT Id, cpm__Final_Payment_Reference__c FROM cpm__Installment__c WHERE cpm__Final_Payment_Reference__c IN :refs])
    problems.add('Installment ' + i.Id + ' already uses payment reference ' + i.cpm__Final_Payment_Reference__c + '.');
  // Unknown-payer cases: warn only, never delete
  for (Account a : [SELECT Id, Name FROM Account WHERE Name IN :UNKNOWN_NAMES])
    warnings.add('Account "' + a.Name + '" (' + a.Id + ') exists; the statement expects it to be unknown.');
  for (Contact c : [SELECT Id, Name FROM Contact WHERE Name IN :UNKNOWN_NAMES])
    warnings.add('Contact "' + c.Name + '" (' + c.Id + ') exists; the statement expects it to be unknown.');
  for (String w : warnings) System.debug('### WARNING: ' + w);
  if (!problems.isEmpty()) {
    for (String p : problems) System.debug('### PROBLEM: ' + p);
    Database.rollback(sp);
    throw new IllegalArgumentException('Setup stopped, nothing was changed: ' + String.join(problems, ' | '));
  }

  // Payers
  Map<String, Account> acc = new Map<String, Account>();
  for (List<String> p : PAYERS) {
    Account a = new Account(Description = TAG);
    if (p[0] == '' || !PERSON_ACCOUNTS) {
      a.Name = (p[0] == '' ? '' : p[0] + ' ') + p[1];
      if (PERSON_ACCOUNTS && businessRT != null) a.RecordTypeId = businessRT;
    } else {
      a.RecordTypeId = personRT; a.put('FirstName', p[0]); a.put('LastName', p[1]);
    }
    if (MULTI_CURRENCY) a.put('CurrencyIsoCode', 'EUR');
    acc.put(p[1], a);
  }
  insert acc.values();
  Map<String, Id> con = new Map<String, Id>();
  if (PERSON_ACCOUNTS) {
    List<Account> accList = acc.values();
    Map<Id, SObject> pc = new Map<Id, SObject>(Database.query('SELECT Id, PersonContactId FROM Account WHERE Id IN :accList'));
    for (String k : acc.keySet()) con.put(k, (Id) pc.get(acc.get(k).Id).get('PersonContactId'));
  } else {
    Map<String, Contact> cs = new Map<String, Contact>();
    for (List<String> p : PAYERS) if (p[0] != '') {
      Contact c = new Contact(FirstName = p[0], LastName = p[1], AccountId = acc.get(p[1]).Id, Description = TAG);
      if (MULTI_CURRENCY) c.put('CurrencyIsoCode', 'EUR');
      cs.put(p[1], c);
    }
    insert cs.values();
    for (String k : cs.keySet()) con.put(k, cs.get(k).Id);
  }
  // Payment profiles
  Map<String, cpm__Payment_Profile__c> pp = new Map<String, cpm__Payment_Profile__c>();
  for (List<String> p : PAYERS) {
    cpm__Payment_Profile__c x = new cpm__Payment_Profile__c(RecordTypeId = rts.get('cpm__Payment_Profile__c.IBAN'),
      cpm__IBAN__c = p[2], cpm__Active__c = true, cpm__Holder_Name__c = (p[0] == '' ? '' : p[0] + ' ') + p[1],
      cpm__Account__c = acc.get(p[1]).Id, cpm__Contact__c = con.get(p[1]));
    if (MULTI_CURRENCY) x.put('CurrencyIsoCode', 'EUR');
    pp.put(p[1], x);
  }
  insert pp.values();
  // Active SEPA mandates for the direct debit payers
  Map<String, cpm__Mandate__c> md = new Map<String, cpm__Mandate__c>();
  for (List<String> r : INST) if (r[4] == 'DD' && !md.containsKey(r[1])) {
    cpm__Mandate__c m = new cpm__Mandate__c(cpm__Payment_Profile__c = pp.get(r[1]).Id, cpm__Active__c = true,
      cpm__Status__c = 'Success', cpm__Type__c = 'Recurring', cpm__Date_Signed__c = SIGNED,
      cpm__Authorization_Method__c = 'paper', cpm__Payment_Processor__c = 'PaymentHub-SEPA', cpm__Target__c = target);
    if (MULTI_CURRENCY) m.put('CurrencyIsoCode', 'EUR');
    md.put(r[1], m);
  }
  insert md.values();
  // Installments
  Map<String, cpm__Installment__c> ins = new Map<String, cpm__Installment__c>();
  for (List<String> r : INST) {
    cpm__Payment_Profile__c p = pp.get(r[1]);
    Boolean dd = r[4] == 'DD', collected = r[5] == 'COLLECTED';
    cpm__Installment__c i = new cpm__Installment__c(cpm__Amount__c = Decimal.valueOf(r[2]),
      cpm__Account__c = p.cpm__Account__c, cpm__Contact__c = p.cpm__Contact__c, cpm__Payment_Profile__c = p.Id,
      cpm__Custom_Payment_Reference__c = r[3], cpm__Payment_Method__c = (dd ? 'Direct Debit' : 'Bank Transfer'),
      cpm__Payment_Processor__c = 'PaymentHub-SEPA', cpm__Status__c = (collected ? 'Collected' : 'New'),
      cpm__Due_Date__c = (collected ? COLLECTED_DUE : OPEN_DUE), cpm__Custom_1__c = TAG + ' entry ' + r[0]);
    if (rts.containsKey('cpm__Installment__c.Receivable')) i.RecordTypeId = rts.get('cpm__Installment__c.Receivable');
    if (dd) { i.cpm__Mandate__c = md.get(r[1]).Id; i.cpm__Target__c = target; }
    if (collected) { i.cpm__Last_Collection_Date__c = COLLECTED_DUE; i.cpm__Collection_Count__c = 1; }
    if (MULTI_CURRENCY) i.put('CurrencyIsoCode', 'EUR');
    ins.put(r[0], i);
  }
  insert ins.values();
  // A payment for each collected installment
  List<cpm__Payment__c> pays = new List<cpm__Payment__c>();
  for (List<String> r : INST) if (r[5] == 'COLLECTED') {
    cpm__Installment__c i = ins.get(r[0]);
    cpm__Payment__c y = new cpm__Payment__c(cpm__Installment__c = i.Id, cpm__Amount__c = i.cpm__Amount__c,
      cpm__Collection_Date__c = COLLECTED_DUE, cpm__Payment_Method__c = i.cpm__Payment_Method__c,
      cpm__Payment_Processor__c = 'PaymentHub-SEPA', cpm__Payment_Profile__c = i.cpm__Payment_Profile__c,
      cpm__Mandate__c = i.cpm__Mandate__c, cpm__Account__c = i.cpm__Account__c, cpm__Contact__c = i.cpm__Contact__c,
      cpm__Payment_Reference__c = r[3], cpm__IBAN__c = pp.get(r[1]).cpm__IBAN__c, cpm__Target__c = i.cpm__Target__c,
      cpm__Description__c = TAG + ' entry ' + r[0]);
    if (MULTI_CURRENCY) y.put('CurrencyIsoCode', 'EUR');
    pays.add(y);
  }
  insert pays;

  // Check what FinDock saved
  Integer bad = 0;
  Map<String, List<String>> expected = new Map<String, List<String>>();
  for (List<String> r : INST) expected.put(TAG + ' entry ' + r[0], r);
  List<cpm__Installment__c> insList = ins.values();
  for (cpm__Installment__c i : [SELECT Name, cpm__Custom_1__c, cpm__Amount__c, cpm__Status__c, cpm__Due_Date__c,
      cpm__Payment_Method__c, cpm__Final_Payment_Reference__c FROM cpm__Installment__c WHERE Id IN :insList ORDER BY cpm__Custom_1__c]) {
    List<String> r = expected.get(i.cpm__Custom_1__c);
    Boolean ok = i.cpm__Final_Payment_Reference__c == r[3] && i.cpm__Status__c == (r[5] == 'COLLECTED' ? 'Collected' : 'New');
    if (!ok) bad++;
    System.debug('### ' + (ok ? 'OK  ' : 'DIFF') + ' entry ' + r[0] + ' | ' + i.Name + ' | ' + r[1] + ' | ' + i.cpm__Amount__c
      + ' | ' + i.cpm__Status__c + ' | due ' + String.valueOf(i.cpm__Due_Date__c) + ' | ' + i.cpm__Payment_Method__c
      + ' | ' + i.cpm__Final_Payment_Reference__c);
  }
  System.debug('### Created: accounts ' + acc.size() + ', contacts ' + con.size() + ', payment profiles ' + pp.size()
    + ', mandates ' + md.size() + ' (target ' + target + '), installments ' + ins.size() + ', payments ' + pays.size()
    + ' | installments that differ from the plan: ' + bad);
}

if (DRY_RUN) { Database.rollback(sp); System.debug('### DRY RUN: rolled back, nothing was saved.'); }
else System.debug('### Done: ' + MODE + ' saved.');
