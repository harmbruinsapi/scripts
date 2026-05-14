#!/usr/bin/env python3
"""
Fix apiClient.js by removing /api/ prefixes from endpoints.
This script properly handles all patterns without breaking template literals.
"""

import re

# Read the file
with open(r'C:\Data\syn\synergytechhub\Project\frontend\src\api\apiClient.js', 'r', encoding='utf-8') as f:
    content = f.read()

# Pattern 1: Direct fetch calls with ${API_BASE_URL}/api/
content = re.sub(r'\$\{API_BASE_URL\}/api/', r'${API_BASE_URL}/', content)

# Pattern 2: this.get('/api/...') - single quotes
content = re.sub(r"this\.get\('/api/", r"this.get('/", content)

# Pattern 3: this.post('/api/...') - single quotes
content = re.sub(r"this\.post\('/api/", r"this.post('/", content)

# Pattern 4: this.put('/api/...') - single quotes
content = re.sub(r"this\.put\('/api/", r"this.put('/", content)

# Pattern 5: this.delete('/api/...') - single quotes
content = re.sub(r"this\.delete\('/api/", r"this.delete('/", content)

# Pattern 6: this.patch('/api/...') - single quotes
content = re.sub(r"this\.patch\('/api/", r"this.patch('/", content)

# Pattern 7: this.request('/api/...') - single quotes
content = re.sub(r"this\.request\('/api/", r"this.request('/", content)

# Pattern 8: Template literals with this.get(`/api/...`)
content = re.sub(r"this\.get\(`/api/", r"this.get(`/", content)

# Pattern 9: Template literals with this.post(`/api/...`)
content = re.sub(r"this\.post\(`/api/", r"this.post(`/", content)

# Pattern 10: Template literals with this.put(`/api/...`)
content = re.sub(r"this\.put\(`/api/", r"this.put(`/", content)

# Pattern 11: Template literals with this.delete(`/api/...`)
content = re.sub(r"this\.delete\(`/api/", r"this.delete(`/", content)

# Pattern 12: Template literals with this.patch(`/api/...`)
content = re.sub(r"this\.patch\(`/api/", r"this.patch(`/", content)

# Pattern 13: Template literals with this.request(`/api/...`)
content = re.sub(r"this\.request\(`/api/", r"this.request(`/", content)

# Write the fixed content back
with open(r'C:\Data\syn\synergytechhub\Project\frontend\src\api\apiClient.js', 'w', encoding='utf-8') as f:
    f.write(content)

print("✅ Fixed apiClient.js successfully!")
print("Removed all /api/ prefixes from endpoint definitions.")
