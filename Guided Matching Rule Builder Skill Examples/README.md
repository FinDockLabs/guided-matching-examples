# Guided Matching test kit: data prep for the example CAMT.053 file

This kit prepares a FinDock org so you can import the example bank statement `GuidedMatchingRulesetSkill_Test_camt053.xml` and try Guided Matching on it. Running the script again resets the data, and it can also remove the data.

| File | What it is |
|---|---|
| `GuidedMatchingRulesetSkill_Test_camt053.xml` | A fictional CAMT.053 bank statement: 22 entries in EUR, booking date 2026-12-07, account NL13TEST0123456789 |
| `WP-GM-TEST_data_prep.apex` | Creates, resets or removes the records that the statement refers to |

The script creates **no target and no Guided Matching setup or rules**. You set those up yourself; building the ruleset is the exercise.

## Before you start

- **Packages:** FinDock, ProcessingHub and SEPA for FinDock are installed. See [Install FinDock](https://docs.findock.com/docs/setup/install-findock). The data was built and tested for **FinDock Standalone** (source connector PaymentHub). The script warns you if the org uses a different connector.
- **ProcessingHub:** connected to the org, with a Chatter group for file exchanges, so you can import bank files. See [Configure ProcessingHub](https://docs.findock.com/docs/setup/configure-processinghub) and [Configure file exchanges](https://docs.findock.com/docs/setup/configure-processinghub#configure-file-exchanges). You don't need this for the alternative below, where AI creates the transactions.
- **Payment methods:** **PaymentHub-SEPA-Bank Transfer** and **PaymentHub-SEPA-Direct Debit** are active. In FinDock Setup, go to Processors & Methods → Installed → SEPA → Payment Methods.
- **Currency:** if the org uses multiple currencies, EUR is active.
- **Your user:** can create accounts, contacts and FinDock records, and has the FinDock permission sets.
- **Target:** to import the statement, you need a SEPA target (bank account) with IBAN **NL13TEST0123456789**. FinDock only processes bank statements for IBANs that are configured as targets. Create it with **Add account**, as described in [Add SEPA targets](https://docs.findock.com/docs/payment-processors/configuring-sepa-dd#add-sepa-targets): FinDock Setup → Processors & Methods → Installed → SEPA → Accounts, with Target PaymentHub SEPA and Type SEPA.
  - Set **CAMT message type** to camt.053. See [Setting up targets for camt.053 processing](https://docs.findock.com/docs/reconciliation/processing-camt-053-files#setting-up-targets-for-camt053-processing).
  - ⚠️ **Turn duplication protection OFF for this target.** With it on, ProcessingHub rejects a statement it has already processed, so you can't upload the same test file a second time. The docs recommend having it on for real bank accounts. This target only exists for testing, so here it should be off.
- **Org:** use a sandbox or demo org. All names and IBANs are fictional (bank code `TEST`).

## How to run it

Install the Salesforce CLI and log in to the org (`sf org login web -a myorg`). Then run:

```
sf apex run -o myorg -f WP-GM-TEST_data_prep.apex
```

Read the lines that start with `###` in the output. The settings are at the top of the script:

| Setting | Default | Meaning |
|---|---|---|
| `MODE` | `'SETUP'` | `'SETUP'` removes earlier test data, then creates it fresh. `'CLEANUP'` only removes it. |
| `DRY_RUN` | `false` | `true` runs everything and reports what it would do, then undoes it. Nothing is saved. Try this first. |
| `REMOVE_STATEMENT_IMPORTS` | `true` | Cleanup also deletes every transaction set for account NL13TEST0123456789, and its transactions. That way you can import the file again. |
| `SEPA_TARGET` | `null` | The target for the 3 direct debit mandates. `null` picks the first SEPA target in the org. |

The whole run is one transaction. If a check fails, the script stops with `PROBLEM:` lines and changes nothing. `WARNING:` lines don't stop it.

## What SETUP creates

| Records | Count | Details |
|---|---|---|
| Payers | 12 | 11 people (person accounts, or account + contact if the org doesn't use person accounts) and the organisation Green Valley Foundation. Description `WP-GM-TEST`. |
| Payment profiles | 12 | Record type IBAN, active, one per payer |
| SEPA mandates | 3 | Aisha Rahman, Daniel Okafor, Mia Schneider: active, status Success, recurring |
| Installments | 15 | 11 open bank transfers due 2026-12-01; 1 collected bank transfer and 3 collected direct debits due 2026-11-01. `Custom 1` = `WP-GM-TEST entry nn`. |
| Payments | 4 | One for each collected installment |

FinDock uses the Custom Payment Reference as the Final Payment Reference, so each installment carries exactly the reference in the statement. The script checks that at the end. Yuki Tanaka, Noah Lindqvist and Priya Nair have a payment profile but no installment.

## The 22 statement entries

| Entry | Payer | Amount | Remittance / end-to-end id | Test case |
|---|---|---|---|---|
| 01–06 | Clarke, Moreau, Rossi, Okafor, Green Valley, Schneider | 25 / 10 / 50 / 15 / 100 / 20 | `FD-2026-0001nn` | Exact reference and amount |
| 07 | Carlos Mendes | 35.00 | `Gift december ref FD-2026-000107 thank you!` | Reference inside other text |
| 08 | Aisha Rahman | 12.50 | `fd2026000108 monthly contribution` | Reference in lower case, no dashes |
| 09 | Liam O'Connor | 40.00 | `Membership 2027 / FD-2026-000109 / L. O'Connor` | Reference between slashes |
| 10–12 | Tanaka, Lindqvist, Nair | 30 / 5 / 75 | no reference | Known IBAN, no open installment |
| 13 | Mateo Garcia | 20.00 | `Gift` | Unknown IBAN and name |
| 14 | Northwind Events Ltd | 250.00 | `Sponsoring event` | Unknown organisation |
| 15 | Anna Kowalski | 8.00 | `FD-2026-999999` | Reference that doesn't exist |
| 16 | Emma Clarke | 30.00 | `FD-2026-000116` | Overpayment (25.00 due) |
| 17 | Lucas Moreau | 5.00 | `FD-2026-000117` | Underpayment (10.00 due) |
| 18 | Sofia Rossi | 25.00 | `FD-2026-000118` | Installment already collected |
| 19–21 | Rahman, Okafor, Schneider (debit) | 12.50 / 15 / 20 | end-to-end id `FD-DD-2026-0002nn` | Direct debit returns, reasons AC04 / MD06 / AM04 |
| 22 | (bank) | 4.75 (debit) | `Bank charges November 2026` | Bank charges, no payer |

Note: when you import the file, ProcessingHub may match some entries itself, on reference or end-to-end id, before Guided Matching runs. See [Automatic matching on ProcessingHub](https://docs.findock.com/docs/reconciliation/processing-bank-statements#automatic-matching-on-processinghub). The settings for it are described in [ProcessingHub matching and advanced settings](https://docs.findock.com/docs/setup/configure-processinghub#processinghub-matching-and-advanced-settings).

## Import the statement

When the data is ready and your Guided Matching setup for the target is active, upload the file. The steps are described in [Upload a bank file for processing](https://docs.findock.com/docs/reconciliation/processing-bank-statements#upload-a-bank-file-for-processing):

1. Open the Chatter group for ProcessingHub file exchanges.
2. Share a new post with `GuidedMatchingRulesetSkill_Test_camt053.xml` attached. Attach one file per post, and keep the file name without spaces.
3. Click **Share**.

ProcessingHub then creates a transaction set for account NL13TEST0123456789. You can follow its progress in the comments ProcessingHub adds to the post. ProcessingHub matches what it can first, and Guided Matching handles the rest. Then review the remaining transactions as described in [Using Guided Matching](https://docs.findock.com/docs/reconciliation/using-guided-matching).

To run the test again:
1. Check that **duplication protection is off** on the target. Otherwise ProcessingHub rejects the file because it has already seen it.
2. Run the script in `SETUP` mode. With `REMOVE_STATEMENT_IMPORTS` on, it also deletes the old transaction set.
3. Upload the file again.

## Alternative: skip the upload and let AI create the transactions

Normally you upload the CAMT file and ProcessingHub turns it into a transaction set. ProcessingHub then matches whatever it can on reference and end-to-end id, and only the rest reaches your Guided Matching ruleset.

To test the **ruleset on all 22 entries**, skip the upload. Instead, let an AI coding assistant (for example Claude Code with the Salesforce CLI) create the transaction set and its 22 transactions straight from the XML, and then start Guided Matching. ProcessingHub isn't involved, so it matches nothing.

Keep in mind:
- This tests Guided Matching, not the full import. Report the results as "Guided Matching on 22 simulated transactions".
- The field mapping below is written by hand and only approximates ProcessingHub's parser.
- The Guided Matching setup for your target must exist and be active first.
- The data prep script must have run in `SETUP` mode first.
- `CLEANUP` removes these transaction sets too: it deletes every set for account NL13TEST0123456789.

Guided Matching starts when **Start Guided Matching** is set to true on a transaction, as described in [Rerunning Guided Matching](https://docs.findock.com/docs/reconciliation/configuring-guided-matching#guided-matching-standard-fields). Review what's left in the transaction set as described in [Using Guided Matching](https://docs.findock.com/docs/reconciliation/using-guided-matching).

This was tested on 2026-12-10, with fresh data from the prep script and an active ruleset:
- Setting the checkbox on the 22 new transactions started one Guided Matching job, which processed all of them in about 2 seconds.
- The results were the same as after starting Guided Matching on the transaction set by hand: 15 matched and 7 in guided review.

### Example prompt

Replace `<org alias>`, `<target name>` and the file path, then paste the prompt into the assistant:

```text
In Salesforce org <org alias>, simulate the import of the bank statement
GuidedMatchingRulesetSkill_Test_camt053.xml (in this folder) without uploading it,
so ProcessingHub does not run. Then start FinDock Guided Matching on it.

1. Find the active cpm__Guided_Matching_Setup__c for object Transaction and target
   "<target name>". Stop and tell me if there isn't exactly one.

2. Create one cpm__Transaction_Set__c from the statement header (<Stmt>):
   cpm__Filename__c = file name, cpm__Filetype__c = 'camt.053',
   cpm__IBAN__c = account IBAN, cpm__Electronic_Sequence_Number__c = ElctrncSeqNb,
   cpm__From_Date__c / cpm__To_Date__c = FrDtTm / ToDtTm,
   opening balance (OPBD) and closing balance (CLBD) with their dates,
   credit and debit entry counts and totals from TxsSummry,
   cpm__Default_Target__c = '<target name>',
   cpm__Default_Payment_Processor__c = 'PaymentHub-SEPA',
   cpm__Guided_Matching_Setup__c = the setup from step 1, cpm__Status__c = 'New',
   and CurrencyIsoCode = 'EUR' if the org uses multiple currencies.

3. Create one cpm__Transaction__c per <Ntry> (22 in total), linked to the set:
   cpm__Entry_Type__c = 'Entry Detail', cpm__Status__c = 'New',
   cpm__Type__c = 'Credit' for CRDT and 'Debit' for DBIT, cpm__Amount__c = Amt,
   cpm__Date__c and cpm__Value_Date__c = BookgDt / ValDt,
   cpm__Entry_Reference__c = NtryRef, cpm__Account_Servicer_Reference__c = AcctSvcrRef,
   cpm__Reported_Payment_Method_Code__c = Domn-Fmly-SubFmlyCd (for example PMNT-RCDT-ESCT),
   cpm__End_To_End_ID__c = EndToEndId,
   cpm__Account_Holder_Name__c and cpm__IBAN__c = the Dbtr for credits or the Cdtr for debits,
   cpm__Remittance_Information__c and cpm__Remittance_Information_Long__c = Ustrd,
   cpm__Reason_Code__c = RtrInf/Rsn/Cd, cpm__Target__c = '<target name>',
   cpm__Raw_XML_entry__c = the full <Ntry> element.
   Leave out fields the entry doesn't have, and leave cpm__Payment_Reference__c empty
   (the reference only appears in the remittance text, as it does after a real import).
   Don't set cpm__Start_Guided_Matching__c yet.
   Anonymous Apex is limited to 32 KB, so insert the transactions through the REST API
   (composite/sobjects, allOrNone true) instead.

4. Read the 22 transactions back and check they match the file:
   the count, the credit and debit totals, and that every status is New.

5. Start Guided Matching: update all 22 transactions in one call, setting
   cpm__Start_Guided_Matching__c = true.

6. Wait until no transaction in the set is still 'New' or 'Processing'. Check every
   30 seconds, for up to 10 minutes. Look at the transactions, not the set: when
   Guided Matching is started this way, the set's own status stays 'New'.

7. Report, per entry (NtryRef): status, matched installment and its Final Payment Reference,
   and for entries that aren't Matched, the last rule in cpm__Guided_Matching_Log__c.
   Then give the totals per status, and how long it took from step 5 to step 6.
   Don't change the Guided Matching setup or any FinDock settings.
```

## What CLEANUP removes

Records are removed in this order:
1. Transactions and transaction sets for NL13TEST0123456789, if `REMOVE_STATEMENT_IMPORTS` is on
2. Payments
3. Installments
4. Recurring payments
5. Mandates
6. Payment profiles with the test IBANs
7. Accounts and contacts with Description `WP-GM-TEST`

Installments and payments that Guided Matching created for the test payers are removed too. Records the statement only mentions, such as Mateo Garcia, are never deleted; the script only warns if they exist. The script doesn't remove your target or your Guided Matching setup.
