#!/bin/bash
# Fix all package declarations and imports after migration

echo "Fixing package declarations and imports..."

# Fix package declarations
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/package com\.synergytechhub\.ai\./package com.synergytechhub.platform./g' {} \;

# Fix imports - update ai package references to platform
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/import com\.synergytechhub\.ai\./import com.synergytechhub.platform./g' {} \;

# Fix specific class name mappings
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/DocumentChunk/DocumentSegment/g' {} \;
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/EncryptedDocument/SecureDocument/g' {} \;
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/SystemErrorLog/SystemAuditLog/g' {} \;

# Fix specific package mappings for cross-references
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/com\.synergytechhub\.platform\.controller\./com.synergytechhub.platform.document.controller./g' {} \;
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/com\.synergytechhub\.platform\.service\./com.synergytechhub.platform.document.service./g' {} \;
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/com\.synergytechhub\.platform\.entity\./com.synergytechhub.platform.document.entity./g' {} \;
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/com\.synergytechhub\.platform\.repository\./com.synergytechhub.platform.document.repository./g' {} \;
find src/main/java/com/synergytechhub/platform -name "*.java" -exec sed -i 's/com\.synergytechhub\.platform\.dto\./com.synergytechhub.platform.document.dto./g' {} \;

echo "Import fixes complete!"