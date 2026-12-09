// Local temporary database only. Never imports production environment files.
import assert from 'node:assert/strict';
import {mkdtemp, rm, copyFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createClient} from '@libsql/client';
import {migrate} from '../src/lib/server/database.ts';

const directory = await mkdtemp(join(tmpdir(), 'tacet-flutter-recovery-'));
const path = join(directory, 'original.db');
const snapshot = join(directory, 'snapshot.db');
const restored = join(directory, 'restored.db');
let original, recovery;
try {
  original = createClient({url: 'file:' + path});
  await migrate(original);
  const versions = (await original.execute('SELECT version FROM schema_migrations ORDER BY version')).rows.map(row => Number(row.version));
  assert.ok(versions.length > 0);
  await original.execute('CREATE TABLE recovery_test_marker (id INTEGER PRIMARY KEY, value TEXT NOT NULL)');
  await original.execute("INSERT INTO recovery_test_marker VALUES (1, 'before-change')");
  await original.execute({sql:'VACUUM INTO ?',args:[snapshot]});
  await original.execute("UPDATE recovery_test_marker SET value='after-change' WHERE id=1");
  assert.equal((await original.execute('SELECT value FROM recovery_test_marker')).rows[0].value,'after-change');
  original.close();
  original = undefined;
  await copyFile(snapshot, restored);
  recovery = createClient({url: 'file:' + restored});
  assert.equal((await recovery.execute('PRAGMA integrity_check')).rows[0].integrity_check,'ok');
  assert.equal((await recovery.execute('SELECT value FROM recovery_test_marker')).rows[0].value,'before-change');
  assert.deepEqual((await recovery.execute('SELECT version FROM schema_migrations ORDER BY version')).rows.map(row=>Number(row.version)),versions);
  console.log('PASS: temporary SQLite snapshot, isolated mutation, restore, integrity and migration history.');
} finally {
  original?.close();
  recovery?.close();
  await rm(directory,{recursive:true,force:true});
}
