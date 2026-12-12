# frozen_string_literal: true

# The MCP tools live in the Mcp::Tools namespace and are loaded explicitly by
# bin/mcp_server, which also requires the mcp gem they depend on. app/mcp is an
# autoload root, so Zeitwerk would expect app/mcp/tools/*.rb to define Tools::*
# and eager loading (production, CI) would fail.
Rails.autoloaders.main.ignore(Rails.root.join("app/mcp"))
