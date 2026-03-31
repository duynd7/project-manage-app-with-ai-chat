# Project Management Application & AI Agent Skill

## Purpose

This project aims to develop a comprehensive project management application and create specialized skills for AI Agents focused on project management tasks. The solution will enable intelligent project coordination, task automation, and workflow optimization through AI-driven capabilities.

## Goals

1. Build a user-friendly project management application that supports:
   - Opening Microsoft Project files (.mpp and .xml formats)
   - Task creation, tracking, and management
   - Team collaboration features
   - Project timeline and milestone tracking
   - Resource allocation and monitoring
   - Offline-first functionality

2. Develop AI Agent skills for:
   - Automated project planning and scheduling
   - Progress monitoring and status reporting
   - Risk identification and mitigation suggestions
   - Resource optimization recommendations
   - Direct file editing via MCP or file manipulation

## Technology Stack

- **Framework**: Flutter (cross-platform desktop/mobile app)
- **Language**: Dart
- **Project File Format**: Microsoft Project (.mpp, .xml)
- **AI Integration**: MCP (Model Context Protocol) and direct file editing
- **State Management**: [To be determined - e.g., Provider, Riverpod, Bloc]
- **Persistence**: [To be determined - e.g., SQLite, Hive, Isar]

## Development Guidelines

### Code Organization
- Follow Flutter official documentation and best practices
- Use clear, descriptive naming conventions for files, classes, and variables
- Organize code into feature-based modules (e.g., project_parser, task_manager, ai_integration)

### AI Agent Integration
- The app should expose project data in a format accessible by AI agents
- Support both MCP server mode and direct file editing for AI manipulation
- Provide clear API documentation for AI skill developers

### Microsoft Project File Support
- Implement parsers for both .mpp (binary) and .xml (Project XML) formats
- Maintain data integrity when reading/writing project files
- Handle edge cases and corrupted files gracefully

### Offline-First Approach
- All core functionality must work without internet connectivity
- Local storage for all project data
- Sync capabilities can be added later (optional)

### Testing
- Write unit tests for business logic
- Write widget tests for UI components
- Write integration tests for critical workflows
