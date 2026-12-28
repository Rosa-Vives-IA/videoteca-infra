import { randomUUID } from 'node:crypto';
import { promises as fs } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const projectRoot = dirname(dirname(fileURLToPath(import.meta.url)));
export const MEMORY_ROOT = resolve(process.env.MEMORY_ROOT || join(projectRoot, '.memory'));
export const CATEGORIES = Object.freeze([
  'architecture', 'decision', 'solution', 'failure', 'convention', 'task_state'
]);

const PROJECT_REGEX = /^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$/;
const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_CONTENT = 20000;

function checkProject(project) {
  if (typeof project !== 'string' || !PROJECT_REGEX.test(project)) {
    throw new Error('Invalid project. Use 1-64 letters, numbers, underscores or hyphens.');
  }
  return project;
}
function checkCategory(category) {
  if (!CATEGORIES.includes(category)) throw new Error(`Invalid category: ${category}`);
  return category;
}
function checkText(value, field, max) {
  if (typeof value !== 'string' || !value.trim() || value.length > max) {
    throw new Error(`${field} must have 1-${max} characters.`);
  }
  return value.trim();
}
function checkTitle(title) {
  const val = checkText(title, 'title', 120);
  if (/[\r\n]/.test(val) || val.includes('-->')) throw new Error('Title must be one line and not contain -->.');
  return val;
}
function checkId(id) {
  if (typeof id !== 'string' || !UUID_REGEX.test(id)) throw new Error('Invalid memory ID.');
  return id;
}
function checkVersion(version) {
  if (!Number.isSafeInteger(version) || version < 1) throw new Error('expected_version must be a positive integer.');
  return version;
}
function format(meta, content) {
  return `<!-- shared-memory-v1\n${JSON.stringify(meta)}\n-->\n\n# ${meta.title}\n\n${content.trim()}\n`;
}
function parse(raw) {
  const match = raw.match(/^<!-- shared-memory-v1\n([^\n]+)\n-->\n\n# ([^\r\n]+)\n\n([\s\S]*)$/);
  if (!match) throw new Error('Invalid memory Markdown format.');
  const meta = JSON.parse(match[1]);
  checkId(meta.id);
  checkProject(meta.project);
  checkCategory(meta.category);
  checkTitle(meta.title);
  if (match[2] !== meta.title) throw new Error('Memory title does not match metadata.');
  if (!Number.isSafeInteger(meta.version) || meta.version < 1) throw new Error('Invalid memory version.');
  return { ...meta, content: match[3].trim() };
}
function memoryPath(project, category, id) {
  return join(MEMORY_ROOT, checkProject(project), checkCategory(category), `${checkId(id)}.md`);
}
async function atomicWrite(filePath, data) {
  const temporary = `${filePath}.${randomUUID()}.tmp`;
  try {
    await fs.writeFile(temporary, data, { encoding: 'utf8', mode: 0o600, flag: 'wx' });
    await fs.rename(temporary, filePath);
  } finally {
    await fs.rm(temporary, { force: true }).catch(() => {});
  }
}
async function findPath(project, id) {
  checkProject(project);
  checkId(id);
  for (const category of CATEGORIES) {
    const path = memoryPath(project, category, id);
    try {
      await fs.access(path);
      return path;
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
    }
  }
  throw new Error('Memory not found.');
}
async function getAll(project, category) {
  checkProject(project);
  if (category !== undefined) checkCategory(category);
  const rows = [];
  for (const cat of category ? [category] : CATEGORIES) {
    const directory = join(MEMORY_ROOT, project, cat);
    let names;
    try {
      names = await fs.readdir(directory);
    } catch (error) {
      if (error.code === 'ENOENT') continue;
      throw error;
    }
    for (const name of names) {
      if (!UUID_REGEX.test(name.replace(/\.md$/, '')) || !name.endsWith('.md')) continue;
      try {
        const item = parse(await fs.readFile(join(directory, name), 'utf8'));
        if (item.project !== project || item.category !== cat || `${item.id}.md` !== name) continue;
        rows.push(item);
      } catch (error) {
        console.error(`Skipped invalid memory: ${join(directory, name)}: ${error.message}`);
      }
    }
  }
  return rows;
}
function summary(item) {
  return {
    id: item.id,
    project: item.project,
    category: item.category,
    title: item.title,
    version: item.version,
    source_agent: item.source_agent,
    updated_at: item.updated_at,
    excerpt: item.content.slice(0, 250)
  };
}
function normalize(text) {
  return text.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
}
function ordered(rows) {
  return rows.sort((a, b) => b.updated_at.localeCompare(a.updated_at) || a.id.localeCompare(b.id));
}
export async function listMemories({ project, category, limit = 30 }) {
  if (!Number.isInteger(limit) || limit < 1 || limit > 100) throw new Error('limit must be 1-100.');
  return ordered(await getAll(project, category)).slice(0, limit).map(summary);
}
export async function searchMemories({ project, query, category, limit = 20 }) {
  if (typeof query !== 'string' || query.length > 200) throw new Error('query must be a string of max 200 characters.');
  if (!Number.isInteger(limit) || limit < 1 || limit > 100) throw new Error('limit must be 1-100.');
  const rows = await getAll(project, category);
  const q = normalize(query.trim());
  if (!q) return ordered(rows).slice(0, limit).map(summary);
  const words = [...new Set(q.split(/\s+/).filter(Boolean))];
  return rows.map(item => {
    const title = normalize(item.title);
    const haystack = normalize(`${item.title} ${item.category} ${item.content}`);
    const matched = words.filter(word => haystack.includes(word));
    const score = (title.includes(q) ? 10 : 0) + (haystack.includes(q) ? 5 : 0) + matched.length;
    return { item, score };
  }).filter(x => x.score > 0)
    .sort((a, b) => b.score - a.score || b.item.updated_at.localeCompare(a.item.updated_at))
    .slice(0, limit).map(x => summary(x.item));
}
export async function readMemory({ project, id }) {
  const path = await findPath(project, id);
  const item = parse(await fs.readFile(path, 'utf8'));
  if (item.project !== project || item.id !== id) throw new Error('Memory metadata mismatch.');
  return item;
}
export async function writeMemory({ project, category, title, content, source_agent = 'unknown' }) {
  checkProject(project);
  checkCategory(category);
  title = checkTitle(title);
  content = checkText(content, 'content', MAX_CONTENT);
  source_agent = checkText(source_agent, 'source_agent', 80);
  if (/[\r\n]/.test(source_agent)) throw new Error('source_agent must be one line.');
  const id = randomUUID();
  const now = new Date().toISOString();
  const meta = { id, project, category, title, source_agent, version: 1, created_at: now, updated_at: now };
  const file = memoryPath(project, category, id);
  await fs.mkdir(dirname(file), { recursive: true });
  await atomicWrite(file, format(meta, content));
  return { ...summary({ ...meta, content }), path: file };
}
async function getLock(filePath) {
  const lock = `${filePath}.lock`;
  for (let attempt = 0; attempt < 40; attempt++) {
    try {
      const handle = await fs.open(lock, 'wx', 0o600);
      await handle.close();
      return async () => { await fs.rm(lock, { force: true }); };
    } catch (error) {
      if (error.code !== 'EEXIST') throw error;
      await new Promise(resolve => setTimeout(resolve, 25));
    }
  }
  throw new Error('Memory is locked by another writer. Check for an orphaned .lock file.');
}
export async function updateMemory({ project, id, expected_version, title, content }) {
  checkProject(project);
  checkId(id);
  checkVersion(expected_version);
  if (title === undefined && content === undefined) throw new Error('Provide title or content.');
  if (title !== undefined) title = checkTitle(title);
  if (content !== undefined) content = checkText(content, 'content', MAX_CONTENT);
  const file = await findPath(project, id);
  const unlock = await getLock(file);
  try {
    const current = parse(await fs.readFile(file, 'utf8'));
    if (current.project !== project || current.id !== id) throw new Error('Memory metadata mismatch.');
    if (current.version !== expected_version) {
      throw new Error(`VERSION_CONFLICT: expected ${expected_version}, actual ${current.version}. Read the memory and retry.`);
    }
    const next = {
      ...current,
      title: title ?? current.title,
      content: content ?? current.content,
      version: current.version + 1,
      updated_at: new Date().toISOString()
    };
    const { content: body, ...meta } = next;
    await atomicWrite(file, format(meta, body));
    return { ...summary(next), path: file };
  } finally {
    await unlock();
  }
}
