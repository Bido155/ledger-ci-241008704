#!/usr/bin/env bash

failures=0

# Phase 1: Structure Check
check_structure() {
    echo "========== PHASE 1: STRUCTURE =========="

    local failed=0

    for dir in batches scripts tests/sample_batches; do
        if [[ -d "$dir" ]]; then
            echo "[PASS] Directory exists: $dir"
        else
            echo "[FAIL] Missing directory: $dir"
            failed=1
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        echo "[PASS] Expected output file exists"
    else
        echo "[FAIL] Missing expected_output.txt"
        failed=1
    fi

    if (( failed > 0 )); then
        ((failures++))
    fi
}


# Phase 2: Script Hygiene & Syntax
check_scripts() {
    echo "========== PHASE 2: SCRIPT CHECK =========="

    local failed=0
    local first_line

    for script in scripts/*.sh; do

        if [[ ! -f "$script" ]]; then
            echo "[FAIL] No shell scripts found"
            failed=1
            break
        fi

        first_line=$(head -n 1 "$script")

        if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
            echo "[PASS] Valid shebang: $script"
        else
            echo "[FAIL] Invalid shebang: $script"
            failed=1
        fi

        if [[ -x "$script" ]]; then
            echo "[PASS] Executable: $script"
        else
            echo "[FAIL] Not executable: $script"
            failed=1
        fi

        if bash -n "$script"; then
            echo "[PASS] Syntax valid: $script"
        else
            echo "[FAIL] Syntax error: $script"
            failed=1
        fi

    done

    if (( failed > 0 )); then
        ((failures++))
    fi
}


# Phase 3: Secret Scan
check_secrets() {
    echo "========== PHASE 3: SECRET SCAN =========="

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then

        echo "[FAIL] Potential secret detected!"
        ((failures++))
    else
        echo "[PASS] No secrets detected"
    fi
}


# Phase 4: CSV Schema Validation
check_batches() {
    echo "========== PHASE 4: CSV VALIDATION =========="

    local failed=0
    local tx_id category status amount extra

    for filepath in batches/*.csv; do

        if [[ ! -f "$filepath" ]]; then
            echo "[FAIL] No CSV files found"
            failed=1
            break
        fi

        if [[ ! -s "$filepath" ]]; then
            echo "[FAIL] Empty CSV file: $filepath"
            failed=1
            continue
        fi

        while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id$category$status$amount$extra" ]]; do

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "[FAIL] Invalid column count or empty field in $filepath"
                failed=1
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "[FAIL] Invalid status in $filepath: $status"
                failed=1
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "[FAIL] Invalid amount in $filepath: $amount"
                failed=1
            fi

        done < "$filepath"

        if (( failed == 0 )); then
            echo "[PASS] CSV schema valid: $filepath"
        fi

    done

    if (( failed > 0 )); then
        ((failures++))
    fi
}


# Phase 5: Functional Test
check_functional_test() {
    echo "========== PHASE 5: FUNCTIONAL TEST =========="

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "[PASS] Functional test passed"
    else
        echo "[FAIL] Functional test failed"
        ((failures++))
    fi
}


# Run all five phases
check_structure
check_scripts
check_secrets
check_batches
check_functional_test


# Final result
if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi

