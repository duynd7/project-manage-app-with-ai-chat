---
name: project-manage
description: |
  AI Agent skill for project management tasks. This skill enables reading, creating, and modifying Microsoft Project files (.xml format) directly on the file system.

version: 1.0.0

author: Claude Code
---

# Project Management AI Agent Skill

## Overview

This skill allows AI agents to work directly with Microsoft Project files (`.xml` format) for project management tasks including:
- Reading and parsing project files
- Creating, updating, and deleting tasks
- Managing resources
- Viewing project statistics and dependencies

## File Format

The skill works with Microsoft Project XML files, which have the following structure:
- Root element: `<Project>` with project metadata
- Tasks section: `<Tasks>` containing multiple `<Task>` elements
- Resources section: `<Resources>` containing multiple `<Resource>` elements
- Assignments section: `<Assignments>` linking tasks to resources

## Capabilities

### Read Operations

1. **List Projects** - Get all available project files
2. **Get Project Summary** - Get overview of project including task counts, completion rate, etc.
3. **Get Tasks** - Get all tasks for a project
4. **Get Task** - Get details of a specific task
5. **Get Resources** - Get all resources for a project
6. **Get Task Dependencies** - Get predecessor/successor relationships
7. **Get Project Statistics** - Get detailed project statistics

### Write Operations

1. **Create Task** - Add a new task to the project
2. **Update Task** - Modify an existing task
3. **Delete Task** - Remove a task from the project
4. **Create Resource** - Add a new resource
5. **Update Resource** - Modify an existing resource
6. **Assign Resource** - Assign a resource to a task

## Data Model

### Project
```json
{
  "id": "string",
  "name": "string",
  "description": "string?",
  "startDate": "ISO8601 datetime",
  "finishDate": "ISO8601 datetime?",
  "taskIds": ["string"],
  "resourceIds": ["string"]
}
```

### Task
```json
{
  "id": "string",
  "projectId": "string",
  "name": "string",
  "startDate": "ISO8601 datetime?",
  "finishDate": "ISO8601 datetime?",
  "duration": "int (minutes)",
  "work": "int? (minutes)",
  "percentComplete": "int?",
  "isMilestone": "bool",
  "constraintType": "enum",
  "predecessorIds": "string? (comma-separated)",
  "priority": "int?"
}
```

### Resource
```json
{
  "id": "string",
  "projectId": "string",
  "name": "string",
  "type": "enum (work/material/cost)",
  "email": "string?",
  "standardRate": "int? (cents per hour)"
}
```

## Usage Examples

### Create a new task
```bash
# Add a task to the project
# Edit the project file and add:
# - Task ID (unique)
# - Task name
# - Duration in minutes
# - Start/finish dates
```

### Update task progress
```bash
# Update percentComplete field of a task
```

### Create a dependency
```bash
# Add predecessor ID to task's predecessorIds field
```

## File Locations

Project files are typically stored in:
- Windows: `%USERPROFILE%\Documents\Projects\*.xml`
- macOS/Linux: `~/Documents/Projects/*.xml`

The app's local database is at:
- Windows: `%LOCALAPPDATA%\project_manage\`

## Common Commands

When working with project files:

1. **Analyze project structure**: Read the XML file to understand the task hierarchy
2. **Identify dependencies**: Look at predecessorIds to understand task relationships
3. **Calculate critical path**: Tasks with isCritical=true are on the critical path
4. **Schedule recommendations**: Consider constraintType when suggesting schedule changes
5. **Resource allocation**: Check resource.maxUnits before assigning

## Constraints

- Task duration is in minutes (480 = 8 hours)
- Work values are also in minutes
- Cost values are in cents (100 = $1.00)
- Dates must be ISO8601 format
- PercentComplete is 0-100

## Error Handling

- Invalid XML: Parse error - check file format
- Missing required fields: Validation error - provide all required data
- Reference errors: Task/resource not found - verify IDs exist
