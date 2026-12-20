// «دفتر الحساب» → ودجات الهاتف
// Paste into the ledger page. Call syncLedgerWidgets(summary) after every change (a new payment, a new balance...),
// with the numbers the page already shows. The phone widgets read the same JSON from the DriveCast server.
// The shape is ledger-summary.example.json (every field is optional; the widgets show what they get).

const LEDGER_BIN = "a87dadfb810dea0d6ca18a42";
const LEDGER_URL = "https://studio.c-p.workers.dev/bin/" + LEDGER_BIN;

let ledgerSyncTimer = null;

/** Send the summary (debounced: many quick changes = one upload). Resolves true when saved. */
function syncLedgerWidgets(summary) {
  clearTimeout(ledgerSyncTimer);
  return new Promise(resolve => {
    ledgerSyncTimer = setTimeout(async () => {
      try {
        const body = JSON.stringify({ ...summary, updatedAt: Date.now() });
        const r = await fetch(LEDGER_URL, { method: "PUT", body });
        resolve(r.ok);
      } catch (e) {
        console.warn("ledger sync failed", e);
        resolve(false);
      }
    }, 1500);
  });
}

/*
Example, with the page's own values:

syncLedgerWidgets({
  currency: "ر.ع",
  today:   { label: "الأحد 20 ديسمبر", from: 453.45, to: 446.45, spent: 7, plan: 520, vsPlan: -73.55 },
  daily:   { normal: 7, today: 3.5, daysLeft: 3, until: "22 ديسمبر", target: 425 },
  cycle:   { endBalance: 414.45, endLabel: "22 ديسمبر", planEnd: 488, salary: 773.6, afterSalary: 1188.05 },
  categories: [{ name: "تسوق", amount: 131.64 }, { name: "صيانة السيارة", amount: 64.09 }],
  total: 401.34,
  count: 58,
});
*/
