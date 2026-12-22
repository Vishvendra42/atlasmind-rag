"""Check the local stack without making billable AI requests or printing secrets."""

import asyncio
import json
import os
import urllib.request

import psycopg
from mcp import ClientSession
from mcp.client.streamable_http import streamablehttp_client


async def main():
    result = {}
    with urllib.request.urlopen("http://qdrant:6333/healthz", timeout=10) as response:
        assert response.status == 200
    result["qdrant"] = "healthy"

    with psycopg.connect(os.environ["DATABASE_URL"], connect_timeout=10) as connection:
        tables = connection.execute(
            "SELECT to_regclass('humanresources.employee'), "
            "to_regclass('sales.salesorderheader'), "
            "to_regclass('operations.support_tickets')"
        ).fetchone()
        assert tables and all(tables), "The enterprise schema has not finished initializing"
        result["enterprise_tables"] = "ready"
        result["support_tickets"] = connection.execute(
            "SELECT count(*) FROM operations.support_tickets"
        ).fetchone()[0]
        permissions = connection.execute(
            "SELECT has_table_privilege(current_user, 'sales.salesorderheader', 'SELECT'), "
            "has_table_privilege(current_user, 'sales.salesorderheader', 'INSERT')"
        ).fetchone()
        assert permissions == (True, False), "The query role must have read-only access"
        result["query_role"] = "read-only"

    async with streamablehttp_client(os.environ["MCP_SERVER_URL"]) as streams:
        async with ClientSession(streams[0], streams[1]) as session:
            await session.initialize()
            tools = await session.list_tools()
            names = {tool.name for tool in tools.tools}
            required = {"query_org_database", "search_documents", "search_web", "list_open_tickets"}
            assert required <= names, f"Missing MCP tools: {sorted(required - names)}"
            result["mcp_tools"] = len(names)
            result["mcp"] = "connected"

    for name in ("GEMINI_API_KEY", "TAVILY_API_KEY"):
        value = os.getenv(name, "").strip()
        result[name] = "configured" if value and not value.upper().startswith("YOUR_") else "needs local configuration"
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    asyncio.run(main())
