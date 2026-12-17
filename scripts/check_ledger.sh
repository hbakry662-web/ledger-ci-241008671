#!/usr/bin/env bash

failures=0

fail() {
    echo "[FAIL] $1" >&2
    failures=$((failures + 1))
}

pass() {
    echo "[PASS] $1"
}

check_structure() {
    local path
    local ok=1

    for path in batches scripts tests/sample_batches; do
        if [[ -d "$path" ]]; then
            :
        else
            fail "Required directory '$path' is missing."
            ok=0
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        :
    else
        fail "tests/expected_output.txt is missing."
        ok=0
    fi

    if (( ok == 1 )); then pass "Phase 1 - Structure"; fi
}

check_scripts() {
    local script first_line ok=1
    shopt -s nullglob
    local scripts=(scripts/*.sh)

    if (( ${#scripts[@]} == 0 )); then
        fail "No shell scripts found in scripts/."
        return
    fi

    for script in "${scripts[@]}"; do
        IFS= read -r first_line < "$script"
        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            fail "$script has an invalid shebang."
            ok=0
        fi
        if [[ ! -x "$script" ]]; then
            fail "$script is not executable."
            ok=0
        fi
        if ! bash -n "$script"; then
            fail "$script contains Bash syntax errors."
            ok=0
        fi
    done

    if (( ok == 1 )); then pass "Phase 2 - Script hygiene and syntax"; fi
}

check_secrets() {
    if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        fail "Potential secret or payment credential found."
    else
        pass "Phase 3 - Secret scan"
    fi
}

check_batches() {
    local file tx_id category status amount extra row_ok
    local ok=1
    shopt -s nullglob
    local csv_files=(batches/*.csv)

    if (( ${#csv_files[@]} == 0 )); then
        fail "No production CSV files found in batches/."
        return
    fi

    for file in "${csv_files[@]}"; do
        if [[ ! -s "$file" ]]; then
            fail "$file is empty."
            ok=0
            continue
        fi

        while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id$category$status$amount$extra" ]]; do
            row_ok=1

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                fail "$file has a row with an invalid number of columns or empty required fields."
                row_ok=0
            fi
            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                fail "$file has an invalid status: '$status'."
                row_ok=0
            fi
            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                fail "$file has a non-integer amount: '$amount'."
                row_ok=0
            elif (( amount <= 0 )); then
                fail "$file has a non-positive amount: '$amount'."
                row_ok=0
            fi
            if (( row_ok == 0 )); then ok=0; fi
        done < "$file"
    done

    if (( ok == 1 )); then pass "Phase 4 - CSV schema validation"; fi
}

check_functional_test() {
    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        pass "Phase 5 - Automated functional test"
    else
        fail "Generated report does not match tests/expected_output.txt."
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
