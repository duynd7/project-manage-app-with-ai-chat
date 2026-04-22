import 'package:mcp_server/mcp_stdio_server.dart';

void main() async {
  final server = McpStdioServer();
  await server.run();
}
