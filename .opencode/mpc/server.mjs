#!/usr/bin/env node
// Minimal dependency-free MCP stdio server (legacy 2025-03-26 protocol).
// Keep stdout strictly for JSON-RPC messages; diagnostics go to stderr.
import readline from 'node:readline';
import { CATEGORIES, listMemories, readMemory, searchMemories, updateMemory, writeMemory } from './store.mjs';

const category = { type: 'string', enum: CATEGORIES };
const project = { type: 'string', description: 'Shared project ID (example: mi-proyecto).' };
const schema = (properties, required) => ({ type: 'object', properties, required, additionalProperties: false });
const tools = [
  {
    name: 'memory_search',
    description: 'Search Markdown memories by project. Keyword search, not semantic/vector search. Consult before editing code.',
    inputSchema: schema({ project, query: { type: 'string', description: 'Keywords to find; empty shows recent memories.' }, category, limit: { type: 'integer', minimum: 1, maximum: 100 } }, ['project', 'query'])
  },
  {
    name: 'memory_list',
    description: 'List the latest memories for a project, optionally filtered by category.',
    inputSchema: schema({ project, category, limit: { type: 'integer', minimum: 1, maximum: 100 } }, ['project'])
  },
  {
    name: 'memory_read',
    description: 'Read one complete Markdown memory and its metadata. Use before changing an existing memory.',
    inputSchema: schema({ project, id: { type: 'string', description: 'UUID from search/list results.' } }, ['project', 'id'])
  },
  {
    name: 'memory_write',
    description: 'Create a new Markdown memory. Record only reusable, verified knowledge and never secrets.',
    inputSchema: schema({
      project,
      category,
      title: { type: 'string', maxLength: 120 },
      content: { type: 'string', maxLength: 20000, description: 'Markdown body with context and supporting evidence.' },
      source_agent: { type: 'string', description: 'Agent that observed or verified the fact.' }
    }, ['project', 'category', 'title', 'content'])
  },
  {
    name: 'memory_update',
    description: 'Update a memory with optimistic version checking. Read it first, then provide expected_version.',
    inputSchema: schema({
      project,
      id: { type: 'string' },
      expected_version: { type: 'integer', minimum: 1 },
      title: { type: 'string', maxLength: 120 },
      content: { type: 'string', maxLength: 20000 }
    }, ['project', 'id', 'expected_version'])
  }
];
const handlers = {
  memory_search: searchMemories,
  memory_list: listMemories,
  memory_read: readMemory,
  memory_write: writeMemory,
  memory_update: updateMemory
};
function send(message) {
  process.stdout.write(`${JSON.stringify(message)}\n`);
}
function success(id, value) { send({ jsonrpc: '2.0', id, result: value }); }
function rpcError(id, code, message) { send({ jsonrpc: '2.0', id, error: { code, message } }); }
function textResult(data, isError = false) {
  return { content: [{ type: 'text', text: JSON.stringify(data, null, 2) }], ...(isError ? { isError: true } : {}) };
}
async function receive(message) {
  if (!message || typeof message !== 'object' || Array.isArray(message)) return;
  if (!Object.hasOwn(message, 'id')) return; // Notification, including notifications/initialized.
  const id = message.id;
  if (message.jsonrpc !== '2.0' || typeof message.method !== 'string') {
    rpcError(id, -32600, 'Invalid JSON-RPC request');
    return;
  }
  switch (message.method) {
    case 'initialize':
      success(id, {
        protocolVersion: '2025-03-26',
        capabilities: { tools: { listChanged: false } },
        serverInfo: { name: 'opencode-md-memory', version: '1.0.0' }
      });
      return;
    case 'ping':
      success(id, {});
      return;
    case 'tools/list':
      success(id, { tools });
      return;
    case 'tools/call': {
      const name = message.params?.name;
      const args = message.params?.arguments ?? {};
      if (!Object.hasOwn(handlers, name)) {
        rpcError(id, -32602, `Unknown tool: ${name}`);
        return;
      }
      try {
        if (!args || typeof args !== 'object' || Array.isArray(args)) throw new Error('Tool arguments must be an object.');
        const data = await handlers[name](args);
        success(id, textResult(data));
      } catch (error) {
        success(id, textResult({ error: error.message }, true));
      }
      return;
    }
    default:
      rpcError(id, -32601, `Method not found: ${message.method}`);
  }
}
const reader = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
reader.on('line', (line) => {
  try {
    const message = JSON.parse(line);
    void receive(message).catch(error => console.error(error));
  } catch (error) {
    rpcError(null, -32700, 'JSON parse error');
  }
});
