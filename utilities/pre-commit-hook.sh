#!/bin/bash
# Pre-commit hook to protect security-critical files
# Install: Copy to .git/hooks/pre-commit and make executable (chmod +x)

echo "🔒 Running security file protection check..."

# List of security-critical files (relative to repo root)
CRITICAL_FILES=(
    "Project/backend/src/main/java/com/synergytechhub/platform/security/JwtAuthenticationFilter.java"
    "Project/backend/src/main/java/com/synergytechhub/platform/core/config/SecurityConfig.java"
    "Project/backend/src/main/java/com/synergytechhub/platform/document/service/DocumentEncryptionService.java"
    "Project/backend/src/main/java/com/synergytechhub/platform/analytics/service/RagService.java"
    "Project/backend/src/main/java/com/synergytechhub/platform/security/filter/IpWhitelistFilter.java"
    "Project/backend/src/main/java/com/synergytechhub/platform/security/service/JwtService.java"
)

# Check if any critical files are being modified
CRITICAL_FILES_MODIFIED=()
for file in "${CRITICAL_FILES[@]}"; do
    if git diff --cached --name-only | grep -q "$file"; then
        CRITICAL_FILES_MODIFIED+=("$file")
    fi
done

# If no critical files modified, allow commit
if [ ${#CRITICAL_FILES_MODIFIED[@]} -eq 0 ]; then
    echo "✅ No security-critical files modified"
    exit 0
fi

# Critical files are being modified - show warning
echo ""
echo "⚠️  =================================================================="
echo "⚠️  WARNING: You are modifying SECURITY-CRITICAL files!"
echo "⚠️  =================================================================="
echo ""
echo "Modified security-critical files:"
for file in "${CRITICAL_FILES_MODIFIED[@]}"; do
    echo "  🔒 $file"
done
echo ""
echo "These files control authentication, authorization, and data encryption."
echo "Any bugs or vulnerabilities could lead to:"
echo "  • Complete authentication bypass"
echo "  • Unauthorized access to customer data"
echo "  • Data breaches and compliance violations"
echo "  • Privilege escalation attacks"
echo ""
echo "Required approvals before merging:"
echo "  ✓ Security team review (minimum 2 approvers)"
echo "  ✓ Penetration testing"
echo "  ✓ Full test coverage (≥95%)"
echo "  ✓ Audit trail documentation"
echo ""
echo "See SECURITY_POLICY.md for the complete change process."
echo ""
echo "─────────────────────────────────────────────────────────────────────"
echo ""

# Ask for confirmation
read -p "Have you completed the security review process? (yes/no): " answer

if [ "$answer" = "yes" ] || [ "$answer" = "YES" ] || [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
    echo ""
    echo "✅ Proceeding with commit"
    echo "⚠️  Remember to:"
    echo "   1. Get security team approval before merging"
    echo "   2. Run full security test suite"
    echo "   3. Document changes in security audit log"
    echo ""
    exit 0
else
    echo ""
    echo "❌ Commit blocked"
    echo ""
    echo "Please complete the security review process first:"
    echo "  1. Submit RFC to security team"
    echo "  2. Get required approvals"
    echo "  3. Complete security testing"
    echo "  4. Document in audit trail"
    echo ""
    echo "Then you can commit with: git commit --no-verify (only if approved)"
    echo ""
    exit 1
fi
