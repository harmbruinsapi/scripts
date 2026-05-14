#!/bin/bash
# Full migration script from ai package to platform package

echo "Starting full migration to platform package structure..."

# Create all necessary directories
mkdir -p src/main/java/com/synergytechhub/platform/{core,security,document,analytics,infrastructure}/{controller,service,entity,repository,dto,config,exception}

# Migrate entities by domain
echo "Migrating entities..."

# Security entities
cp src/main/java/com/synergytechhub/ai/entity/User.java src/main/java/com/synergytechhub/platform/security/entity/
cp src/main/java/com/synergytechhub/ai/entity/ApiKey.java src/main/java/com/synergytechhub/platform/security/entity/
cp src/main/java/com/synergytechhub/ai/entity/OAuthConfig.java src/main/java/com/synergytechhub/platform/security/entity/
cp src/main/java/com/synergytechhub/ai/entity/SamlConfig.java src/main/java/com/synergytechhub/platform/security/entity/

# Document entities  
cp src/main/java/com/synergytechhub/ai/entity/DocumentChunk.java src/main/java/com/synergytechhub/platform/document/entity/DocumentSegment.java
cp src/main/java/com/synergytechhub/ai/entity/EncryptedDocument.java src/main/java/com/synergytechhub/platform/document/entity/SecureDocument.java
cp src/main/java/com/synergytechhub/ai/entity/SolutionGroup.java src/main/java/com/synergytechhub/platform/document/entity/
cp src/main/java/com/synergytechhub/ai/entity/DocumentParagraph.java src/main/java/com/synergytechhub/platform/document/entity/

# Infrastructure entities
cp src/main/java/com/synergytechhub/ai/entity/SystemErrorLog.java src/main/java/com/synergytechhub/platform/infrastructure/entity/SystemAuditLog.java
cp src/main/java/com/synergytechhub/ai/entity/AuditLog.java src/main/java/com/synergytechhub/platform/infrastructure/entity/
cp src/main/java/com/synergytechhub/ai/entity/CustomerConfig.java src/main/java/com/synergytechhub/platform/infrastructure/entity/

# Core entities
cp src/main/java/com/synergytechhub/ai/entity/Question.java src/main/java/com/synergytechhub/platform/core/entity/
cp src/main/java/com/synergytechhub/ai/entity/Approval.java src/main/java/com/synergytechhub/platform/core/entity/

echo "Migrating controllers..."

# Security controllers
cp src/main/java/com/synergytechhub/ai/controller/AuthController.java src/main/java/com/synergytechhub/platform/security/controller/
cp src/main/java/com/synergytechhub/ai/controller/SamlController.java src/main/java/com/synergytechhub/platform/security/controller/
cp src/main/java/com/synergytechhub/ai/controller/OAuth2Controller.java src/main/java/com/synergytechhub/platform/security/controller/

# Document controllers
cp src/main/java/com/synergytechhub/ai/controller/DocumentController.java src/main/java/com/synergytechhub/platform/document/controller/DocumentManagementController.java
cp src/main/java/com/synergytechhub/ai/controller/PdfController.java src/main/java/com/synergytechhub/platform/document/controller/
cp src/main/java/com/synergytechhub/ai/controller/EncryptedDocumentController.java src/main/java/com/synergytechhub/platform/document/controller/SecureDocumentController.java

# Infrastructure controllers
cp src/main/java/com/synergytechhub/ai/controller/AdminController.java src/main/java/com/synergytechhub/platform/infrastructure/controller/SystemAdministrationController.java
cp src/main/java/com/synergytechhub/ai/controller/SystemMonitoringController.java src/main/java/com/synergytechhub/platform/infrastructure/controller/
cp src/main/java/com/synergytechhub/ai/controller/AuditController.java src/main/java/com/synergytechhub/platform/infrastructure/controller/

# Analytics controllers
cp src/main/java/com/synergytechhub/ai/controller/VectorController.java src/main/java/com/synergytechhub/platform/analytics/controller/SearchController.java
cp src/main/java/com/synergytechhub/ai/qa/RagController.java src/main/java/com/synergytechhub/platform/analytics/controller/IntelligentSearchController.java

echo "Migrating services..."

# Security services
cp src/main/java/com/synergytechhub/ai/service/JwtService.java src/main/java/com/synergytechhub/platform/security/service/
cp src/main/java/com/synergytechhub/ai/service/UserService.java src/main/java/com/synergytechhub/platform/security/service/
cp src/main/java/com/synergytechhub/ai/service/ApiKeyService.java src/main/java/com/synergytechhub/platform/security/service/

# Document services
cp src/main/java/com/synergytechhub/ai/service/DocumentService.java src/main/java/com/synergytechhub/platform/document/service/
cp src/main/java/com/synergytechhub/ai/service/DocumentEncryptionService.java src/main/java/com/synergytechhub/platform/document/service/
cp src/main/java/com/synergytechhub/ai/ingest/IngestService.java src/main/java/com/synergytechhub/platform/document/service/DocumentIngestionService.java

# Infrastructure services
cp src/main/java/com/synergytechhub/ai/service/AuditService.java src/main/java/com/synergytechhub/platform/infrastructure/service/
cp src/main/java/com/synergytechhub/ai/service/SystemMonitoringService.java src/main/java/com/synergytechhub/platform/infrastructure/service/

# Analytics services
cp src/main/java/com/synergytechhub/ai/service/VectorSearchService.java src/main/java/com/synergytechhub/platform/analytics/service/SemanticSearchService.java
cp src/main/java/com/synergytechhub/ai/qa/RagService.java src/main/java/com/synergytechhub/platform/analytics/service/IntelligentSearchService.java

echo "Migrating repositories..."

# Security repositories
cp src/main/java/com/synergytechhub/ai/repository/UserRepository.java src/main/java/com/synergytechhub/platform/security/repository/
cp src/main/java/com/synergytechhub/ai/repository/ApiKeyRepository.java src/main/java/com/synergytechhub/platform/security/repository/

# Document repositories
cp src/main/java/com/synergytechhub/ai/repository/DocumentChunkRepository.java src/main/java/com/synergytechhub/platform/document/repository/DocumentSegmentRepository.java
cp src/main/java/com/synergytechhub/ai/repository/SolutionGroupRepository.java src/main/java/com/synergytechhub/platform/document/repository/
cp src/main/java/com/synergytechhub/ai/repository/EncryptedDocumentRepository.java src/main/java/com/synergytechhub/platform/document/repository/SecureDocumentRepository.java

# Infrastructure repositories
cp src/main/java/com/synergytechhub/ai/repository/SystemErrorLogRepository.java src/main/java/com/synergytechhub/platform/infrastructure/repository/SystemAuditLogRepository.java
cp src/main/java/com/synergytechhub/ai/repository/AuditLogRepository.java src/main/java/com/synergytechhub/platform/infrastructure/repository/

echo "Migrating DTOs..."
cp src/main/java/com/synergytechhub/ai/dto/*.java src/main/java/com/synergytechhub/platform/document/dto/

echo "Migrating configurations..."
cp src/main/java/com/synergytechhub/ai/config/*.java src/main/java/com/synergytechhub/platform/core/config/

echo "Migration complete! Now updating package declarations and imports..."
echo "Note: You'll need to update all package declarations and import statements manually."