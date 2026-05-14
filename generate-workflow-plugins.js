/**
 * Workflow Actions → Plugin System Converter
 * 
 * This script converts existing workflow actions into plugin definitions
 * that can be loaded into the plugin marketplace system.
 */

const fs = require('fs');
const path = require('path');

// Manually define the workflow actions based on actions.js
const actions = [
    { type: 'start-document', label: '🔒 Document Workflow', description: 'Trigger when document uploaded', category: 'Triggers' },
    { type: 'start-cargo', label: '📦 Cargo Workflow', description: 'Trigger when cargo processing starts', category: 'Triggers' },
    { type: 'trigger-webhook', label: '📨 Webhook Trigger', description: 'Trigger via external webhook', category: 'Triggers' },
    { type: 'extract', label: '📄 Extract Text', description: 'Extract and process text from documents', category: 'Document & AI' },
    { type: 'multi-question-extract', label: '📝 Multi-Question Extract', description: 'Extract multiple data points from documents', category: 'Document & AI' },
    { type: 'prompt', label: '🤖 AI Prompt', description: 'Process with custom AI prompt', category: 'Document & AI' },
    { type: 'photo-capture', label: '📷 Photo Capture', description: 'Capture and analyze photos', category: 'Document & AI' },
    { type: 'cargo-analyze', label: '📦 Analyze Cargo', description: 'AI-powered cargo space analysis', category: 'Cargo Management' },
    { type: 'cargo-create-plan', label: '🚚 Create Loading Plan', description: 'Generate optimal loading plan', category: 'Cargo Management' },
    { type: 'cargo-optimize', label: '⚡ Optimize Cargo', description: 'Optimize cargo space utilization', category: 'Cargo Management' },
    { type: 'send-email', label: '📧 Send Email', description: 'Send email notifications', category: 'Communication' },
    { type: 'swagger-import', label: '🔌 Import API', description: 'Import API from Swagger/OpenAPI spec', category: 'Integration' },
    { type: 'api-call', label: '🔗 API Call', description: 'Make HTTP API request', category: 'Integration' },
    { type: 'http-post', label: '🌐 Send to API', description: 'POST data to external API', category: 'Integration' },
    { type: 'webhook-incoming', label: '📨 Webhook (Incoming)', description: 'Receive webhook from external system', category: 'Integration' },
    { type: 'webhook-outgoing', label: '📨 Webhook (Outgoing)', description: 'Send webhook to external system', category: 'Integration' },
    { type: 'condition', label: '🔀 Decision', description: 'Branch workflow based on condition', category: 'Control Flow' },
    { type: 'loop', label: '🔄 Loop', description: 'Repeat actions multiple times', category: 'Control Flow' },
    { type: 'transform', label: '🔄 Transform', description: 'Transform and map data', category: 'Control Flow' }
];

const ACTION_CATEGORIES = {
    TRIGGERS: 'Triggers',
    DOCUMENT_AI: 'Document & AI',
    CARGO: 'Cargo Management',
    COMMUNICATION: 'Communication',
    INTEGRATION: 'Integration',
    CONTROL_FLOW: 'Control Flow'
};// Icon mapping for action types
const ICON_MAP = {
    'start': '📍',
    'start-document': '🔒',
    'start-cargo': '📦',
    'trigger-webhook': '📨',
    'swagger-import': '🔌',
    'prompt': '🤖',
    'extract': '📄',
    'multi-question-extract': '📝',
    'photo-capture': '📷',
    'cargo-analyze': '📦',
    'cargo-create-plan': '🚚',
    'cargo-optimize': '⚡',
    'condition': '🔀',
    'http-post': '🌐',
    'send-email': '📧',
    'loop': '🔄',
    'transform': '🔄',
    'api-call': '🔗',
    'webhook-incoming': '📨',
    'webhook-outgoing': '📨'
};

// Generate tags for each action
function generateTags(action) {
    const tags = [];
    const type = action.type.toLowerCase();
    const desc = action.description.toLowerCase();

    // Add type-based tags
    if (type.includes('cargo')) tags.push('cargo', 'logistics');
    if (type.includes('document') || type.includes('extract')) tags.push('document', 'extraction');
    if (type.includes('email')) tags.push('email', 'notification', 'communication');
    if (type.includes('webhook')) tags.push('webhook', 'integration', 'automation');
    if (type.includes('ai') || type.includes('prompt')) tags.push('ai', 'machine-learning');
    if (type.includes('api')) tags.push('api', 'integration');
    if (type.includes('condition') || type.includes('loop')) tags.push('control-flow', 'logic');

    // Add description-based tags
    if (desc.includes('ai')) tags.push('ai');
    if (desc.includes('photo') || desc.includes('image')) tags.push('photo', 'vision');
    if (desc.includes('optimize')) tags.push('optimization');
    if (desc.includes('analyze')) tags.push('analysis');

    return [...new Set(tags)]; // Remove duplicates
}

// Get requirements for each action
function getRequirements(action) {
    const type = action.type;
    const requirements = {};

    // Check config schema for requirements
    if (action.configSchema && typeof action.configSchema === 'object') {
        if (action.configSchema.model) requirements.aiModel = true;
        if (type.includes('document') || type.includes('extract')) {
            requirements.documentAccess = true;
        }
        if (type.includes('email')) {
            requirements.emailService = true;
        }
        if (type.includes('cargo')) {
            requirements.visionAI = true;
        }
        if (type.includes('webhook') || type.includes('api')) {
            requirements.networkAccess = true;
        }
    }

    return requirements;
}

// Convert workflow actions to plugins
function convertActionsToPlugins() {
    console.log('🔄 Converting workflow actions to plugins...\n');

    const plugins = actions.map((action, index) => {
        const plugin = {
            pluginId: `plugin-${action.type}`,
            name: action.label.replace(/^[📄📦🤖🔀📧🌐🔄🔗📨📍🔒📷🚚⚡📝🔌]/g, '').trim(), // Remove emoji from name
            displayName: action.label, // Keep emoji in display name
            description: action.description,
            version: '1.0.0',
            category: action.category || 'Other',
            icon: ICON_MAP[action.type] || '⚙️',
            author: 'SynergyTechHub',
            authorEmail: 'plugins@synergytechhub.com',
            type: 'workflow-node',
            workflowNodeType: action.type,
            configSchema: action.configSchema,
            executionHandler: `${action.type}Handler`,
            tags: generateTags(action),
            requirements: getRequirements(action),
            isSystemPlugin: true,
            canUninstall: false,
            canDisable: true,
            sortOrder: index,
            documentation: {
                description: action.description,
                usage: `Drag this node onto the workflow canvas to use it.`,
                category: action.category || 'Other'
            },
            metadata: {
                createdAt: new Date().toISOString(),
                updatedAt: new Date().toISOString(),
                downloads: 0,
                rating: 5.0,
                reviews: 0
            }
        };

        console.log(`✅ ${plugin.displayName} (${plugin.pluginId})`);
        return plugin;
    });

    console.log(`\n📊 Total plugins generated: ${plugins.length}`);
    return plugins;
}

// Group plugins by category for statistics
function generateStatistics(plugins) {
    const stats = {
        total: plugins.length,
        byCategory: {},
        byType: {},
        withAI: 0,
        withDocumentAccess: 0,
        withEmailService: 0,
        withNetworkAccess: 0
    };

    plugins.forEach(plugin => {
        // Count by category
        const cat = plugin.category;
        stats.byCategory[cat] = (stats.byCategory[cat] || 0) + 1;

        // Count requirements
        if (plugin.requirements.aiModel) stats.withAI++;
        if (plugin.requirements.documentAccess) stats.withDocumentAccess++;
        if (plugin.requirements.emailService) stats.withEmailService++;
        if (plugin.requirements.networkAccess) stats.withNetworkAccess++;
    });

    return stats;
}

// Main execution
function main() {
    console.log('╔════════════════════════════════════════════════╗');
    console.log('║  Workflow Actions → Plugin System Converter   ║');
    console.log('╚════════════════════════════════════════════════╝\n');

    try {
        // Convert actions to plugins
        const plugins = convertActionsToPlugins();

        // Generate statistics
        const stats = generateStatistics(plugins);

        // Save to JSON file
        const outputPath = path.join(process.cwd(), 'workflow-plugins.json');
        fs.writeFileSync(outputPath, JSON.stringify(plugins, null, 2));
        console.log(`\n💾 Saved to: ${outputPath}`);

        // Save statistics
        const statsPath = path.join(process.cwd(), 'workflow-plugins-stats.json');
        fs.writeFileSync(statsPath, JSON.stringify(stats, null, 2));
        console.log(`📊 Statistics saved to: ${statsPath}`);

        // Print summary
        console.log('\n╔════════════════════════════════════════════════╗');
        console.log('║              CONVERSION SUMMARY                ║');
        console.log('╚════════════════════════════════════════════════╝\n');
        console.log(`Total Plugins: ${stats.total}\n`);
        console.log('By Category:');
        Object.entries(stats.byCategory).forEach(([cat, count]) => {
            console.log(`  • ${cat}: ${count}`);
        });
        console.log('\nRequirements:');
        console.log(`  • AI Model: ${stats.withAI}`);
        console.log(`  • Document Access: ${stats.withDocumentAccess}`);
        console.log(`  • Email Service: ${stats.withEmailService}`);
        console.log(`  • Network Access: ${stats.withNetworkAccess}`);

        console.log('\n✅ Conversion complete!\n');
        console.log('Next steps:');
        console.log('  1. Review workflow-plugins.json');
        console.log('  2. Create database migration (V20)');
        console.log('  3. Implement auto-installation service');
        console.log('  4. Update WorkflowDesigner to load from API\n');

    } catch (error) {
        console.error('❌ Error:', error.message);
        process.exit(1);
    }
}

// Run if executed directly
if (require.main === module) {
    main();
}

module.exports = { convertActionsToPlugins, generateStatistics };
