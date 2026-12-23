# statement-maker

Give it a trial balance and a list of year-end adjustments, and it produces the income statement and the statement of financial position, with a numbered working note and double entry behind every adjustment. Ruby, from the command line.

It grew out of a financial accounting exercise at KCA University: the same adjustments that take an afternoon by hand, done the same way each time. The example business and its figures are made up.

```text
$ statement-maker make examples/trial_balance.csv examples/adjustments.yml

Jirani Hardware
Income statement for the year ended 31 December 2025
==================================================================

Revenue
  Sales                                                 2,480,000
  Returns inwards                                         (30,000)
                                                  ----------------
Net sales                                               2,450,000

Cost of sales
  Opening inventory                                       186,000
  Purchases                                             1,386,000
  Returns outwards                                        (15,000)
  Carriage inwards                                         24,000
                                                  ----------------
Cost of goods available for sale                        1,581,000
  Closing inventory                                      (212,000)
  Goods lost to flood                                     (28,000)
                                                  ----------------
Cost of sales                                           1,341,000

Gross profit                                            1,109,000
                                                  ================

Other income
  Rent income                                             180,000

Expenses
  Salaries and wages                                      348,000
  Electricity and water                                    72,200
  Insurance                                                40,500
  Delivery costs                                           41,500
  Depreciation: shop fittings                              36,000
  Depreciation: delivery van                              168,750
  Bad debts                                                 8,000
  Loss from flood                                           7,000
  Increase in allowance for doubtful debts                  1,500
                                                  ----------------
Total expenses                                            723,450

Net profit for the year                                   565,550
                                                  ================
```

The same command also prints the statement of financial position, the notes and four ratios. Add `-o accounts.html` for a page that prints cleanly on A4, or `-o accounts.csv` for a spreadsheet.

## Try it

You need Ruby 3.2 or later.

```bash
git clone https://github.com/LEONARD-CCNA/statement-maker && cd statement-maker
bundle install
ruby exe/statement-maker make examples/trial_balance.csv examples/adjustments.yml
```

## When the trial balance doesn't balance

`check` looks for the mistakes a bookkeeper looks for first: a balance on the wrong side (exactly half the difference), two digits swapped (the difference divides by 9), an amount left out, and accounts sitting on an unusual side. It exits with code 2 if anything needs attention.

```text
$ statement-maker check examples/does_not_balance.csv
Debits           5,648,000
Credits          5,630,000
It is out by 18,000.
- If nothing is on the wrong side, look for a missing balance of 18,000 on the credit side.
- The difference divides by 9, which often means two digits were swapped. Check Opening inventory, Carriage inwards, Bank, Drawings.
```

Here carriage inwards was typed as 42,000 in place of 24,000.

## The two files

**The trial balance** is a CSV with the columns `account`, `category`, `debit` and `credit`. The category decides where the account goes: `sales`, `returns inwards`, `opening inventory`, `purchases`, `returns outwards`, `carriage inwards`, `other income`, `expense`, `non-current asset`, `accumulated depreciation`, `receivables`, `allowance for doubtful debts`, `current asset`, `bank`, `capital`, `drawings`, `non-current liability` or `current liability`.

**The adjustments** are a YAML file, like [examples/adjustments.yml](examples/adjustments.yml):

| Kind | Needs | Can also take |
| --- | --- | --- |
| `closing inventory` | `amount` | |
| `accrued expense`, `prepaid expense` | `account`, `amount` | |
| `accrued income`, `income received in advance` | `account`, `amount` | |
| `depreciation` | `asset`, `rate` | `method` (`straight line` or `reducing balance`), `months`, `residual` |
| `write off debt` | `amount` | `customer` |
| `allowance for doubtful debts` | `percent` | |
| `inventory lost` | `cost` | `insurance`, `reason` |
| `goods taken by owner` | `cost` | |
| `journal` | `debit`, `credit`, `amount` | `reason` |

## How it stays right

- Every adjustment is posted as a balanced double entry before any statement is built, so the two statements can't disagree.
- Bad debts are always written off before the allowance is worked out, whatever order they are listed in.
- An asset is never depreciated below its residual value.
- Amounts are whole cents, never floats.
- One test throws 300 random sets of adjustments at it and checks that the position balances every time.

```bash
bundle exec rake      # 27 tests
bundle exec rubocop
```

It covers a sole trader. Company accounts (share capital, dividends, tax) and partnerships are not covered.
