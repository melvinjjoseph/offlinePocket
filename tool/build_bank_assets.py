"""Builds assets/banks/ from upstream sources. Re-run to refresh.

Usage:
  python tool/build_bank_assets.py <indian-banks checkout> <binlist-data.csv> <amex.svg> <out dir>

Sources (see assets/banks/SOURCE.md):
  - logos + names: github.com/praveenpuglia/indian-banks (no licence stated)
  - BIN prefixes:  github.com/Techbuddie-Solutions/binlist-data bins.csv (CC-BY-4.0;
                   merge of iannuttall/binlist-data and venelinkochev/bin-list-data)
  - Amex mark:     github.com/simple-icons/simple-icons (CC0)
"""
import csv
import json
import os
import shutil
import sys

# Issuer-name keyword -> bank code. First match wins, so merged/renamed
# banks map to their current successor and more specific names come first.
ISSUER_RULES = [
    ('AMERICAN EXPRESS', 'amex'),
    ('AEBC INDIA', 'amex'),                 # American Express Banking Corp.
    ('SBI CARD', 'sbin'),
    ('STATE BANK OF INDIA', 'sbin'),
    ('HDFC', 'hdfc'),
    ('CENTURION BANK OF PUNJAB', 'hdfc'),   # merged into HDFC 2008
    ('ICICI', 'icic'),
    ('AXIS', 'utib'),
    ('UTI BANK', 'utib'),                   # renamed Axis 2007
    ('KOTAK', 'kkbk'),
    ('ING VYSYA', 'kkbk'),                  # merged into Kotak 2015
    ('INDUSIND', 'indb'),
    ('YES BANK', 'yesb'),
    ('IDFC', 'idfb'),
    ('RATNAKAR', 'ratn'),
    ('RBL', 'ratn'),
    ('FEDERAL BANK', 'fdrl'),
    ('IDBI', 'ibkl'),
    ('BANK OF BARODA', 'barb'),
    ('VIJAYA BANK', 'barb'),                # merged into BoB 2019
    ('DENA BANK', 'barb'),                  # merged into BoB 2019
    # "... BANK OF INDIA" names must precede the bare 'BANK OF INDIA' rule.
    ('CENTRAL BANK OF INDIA', 'cbin'),
    ('UNION BANK OF INDIA', 'ubin'),
    ('UNITED BANK OF INDIA', 'punb'),       # merged into PNB 2020
    ('INDUSTRIAL DEVELOPMENT BANK', 'ibkl'),
    ('SMALL INDUSTRIES DEVELOPMENT', None),  # SIDBI — no logo, don't guess
    ('EXPORT-IMPORT BANK', None),            # EXIM — no logo, don't guess
    ('BANK OF INDIA', 'bkid'),
    ('CORPORATION BANK', 'ubin'),           # merged into Union 2020
    ('ANDHRA BANK', 'ubin'),                # merged into Union 2020
    ('CANARA', 'cnrb'),
    ('SYNDICATE BANK', 'cnrb'),             # merged into Canara 2020
    ('PUNJAB NATIONAL', 'punb'),
    ('ORIENTAL BANK OF COMMERCE', 'punb'),  # merged into PNB 2020
    ('ALLAHABAD BANK', 'idib'),             # merged into Indian Bank 2020
    ('INDIAN OVERSEAS', 'ioba'),
    ('SOUTH INDIAN BANK', 'sibl'),          # must precede 'INDIAN BANK'
    ('INDIAN BANK', 'idib'),
    ('BANK OF MAHARASHTRA', 'mahb'),
    ('STANDARD CHARTERED', 'scbl'),
    # Citi India's consumer cards moved to Axis Bank in 2023.
    ('CITIBANK', 'utib'),
    ('CITICORP', 'utib'),
    ('CITI PREPAID', 'utib'),
    ('HONGKONG AND SHANGHAI', 'hsbc'),
    ('HSBC', 'hsbc'),
    ('DBS', 'dbss'),
    ('DEVELOPMENT CREDIT BANK', 'dcbl'),
    ('DHANALAKSHMI', 'dlxb'),
    ('JAMMU AND KASHMIR', 'jaka'),
    ('KARNATAKA BANK', 'karb'),
    ('KARUR VYSYA', 'kvbl'),
    ('CATHOLIC SYRIAN', 'csbk'),
    ('CITY UNION', 'ciub'),
    ('DEUTSCHE', 'deut'),
    ('BNP PARIBAS', 'bnpa'),
    ('BARCLAYS', 'barc'),
    ('UCO BANK', 'ucba'),
    ('TAMILNAD MERCANTILE', 'tmbl'),
    ('BANDHAN', 'bdbl'),
    ('AU SMALL FINANCE', 'aubl'),
    ('PUNJAB & SIND', 'psib'),
    ('PUNJAB AND SIND', 'psib'),
    ('EQUITAS', 'esfb'),
    ('UJJIVAN', 'ujvn'),
    ('UTKARSH', 'utks'),
    ('SURYODAY', 'sury'),
    ('ESAF', 'esmf'),
    ('JANA SMALL', 'jsfb'),
    ('AIRTEL PAYMENTS', 'airp'),
    ('PAYTM PAYMENTS', 'pytm'),
    ('FINO PAYMENTS', 'fino'),
    ('INDIA POST PAYMENTS', 'ipos'),
]

AMEX_BLUE = '#006FCF'


def main(src, bins_csv, amex_svg, out):
    names = json.load(open(os.path.join(src, 'data', 'banks.json'), encoding='utf-8'))
    logos = os.path.join(src, 'assets', 'logos')

    # Clear generated files only; hand-written docs (SOURCE.md) survive.
    os.makedirs(out, exist_ok=True)
    for entry in os.listdir(out):
        path = os.path.join(out, entry)
        if os.path.isdir(path):
            shutil.rmtree(path)
        elif entry.endswith('.json'):
            os.remove(path)

    banks = {}
    for code in sorted(os.listdir(logos)):
        if code not in names:
            continue
        dst = os.path.join(out, code)
        os.makedirs(dst)
        have = [k for k in ('symbol', 'logo') if os.path.isfile(os.path.join(logos, code, k + '.svg'))]
        if not have:
            continue
        for k in ('symbol', 'logo'):
            pick = k if k in have else have[0]  # fall back to the other variant
            shutil.copy(os.path.join(logos, code, pick + '.svg'), os.path.join(dst, k + '.svg'))
        banks[code] = names[code]

    # Amex: single-colour mark, filled with the brand blue.
    svg = open(amex_svg, encoding='utf-8').read()
    svg = svg.replace('<svg ', '<svg fill="%s" ' % AMEX_BLUE, 1)
    os.makedirs(os.path.join(out, 'amex'))
    for k in ('symbol', 'logo'):
        open(os.path.join(out, 'amex', k + '.svg'), 'w', encoding='utf-8').write(svg)
    banks['amex'] = 'American Express'

    prefixes = {'34': 'amex', '37': 'amex'}
    for row in csv.DictReader(open(bins_csv, encoding='utf-8', errors='ignore')):
        if row['alpha_2'] != 'IN':
            continue
        issuer = row['issuer'].upper()
        code = next((c for kw, c in ISSUER_RULES if kw in issuer), None)
        if code and code in banks and len(row['bin']) >= 6:
            prefixes[row['bin'][:6]] = code

    json.dump(dict(sorted(banks.items())), open(os.path.join(out, 'banks.json'), 'w', encoding='utf-8'),
              indent=1, ensure_ascii=False)
    json.dump(dict(sorted(prefixes.items())), open(os.path.join(out, 'bins.json'), 'w', encoding='utf-8'),
              indent=0)
    print('banks', len(banks), 'prefixes', len(prefixes))


if __name__ == '__main__':
    main(*sys.argv[1:5])
