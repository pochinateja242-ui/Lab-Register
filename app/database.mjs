import {DatabaseSync} from 'node:sqlite';
import {mkdirSync,existsSync,readFileSync} from 'node:fs';
import path from 'node:path';
import {createHash,randomUUID} from 'node:crypto';
export const initialState=()=>({schema:2,workflow:2,records:[],masters:{customers:[],products:['Magnesia Carbon Brick'],qualities:[]},specifications:[],brickSpecifications:[],masterTrash:[],audit:[],revision:0});
const hash=s=>createHash('sha256').update(s).digest('hex');
export class DatabaseRepository{
 constructor(filename){this.filename=path.resolve(filename);mkdirSync(path.dirname(this.filename),{recursive:true});this.db=new DatabaseSync(this.filename);this.db.exec(`PRAGMA foreign_keys=ON; PRAGMA journal_mode=WAL; PRAGMA busy_timeout=5000; PRAGMA synchronous=FULL;
 CREATE TABLE IF NOT EXISTS schema_version(version INTEGER PRIMARY KEY); INSERT OR IGNORE INTO schema_version VALUES(1);
 CREATE TABLE IF NOT EXISTS users(id TEXT PRIMARY KEY,login_id TEXT NOT NULL COLLATE NOCASE UNIQUE,email TEXT NOT NULL COLLATE NOCASE UNIQUE,role TEXT NOT NULL,active INTEGER NOT NULL,json TEXT NOT NULL CHECK(json_valid(json)));
 CREATE TABLE IF NOT EXISTS app_state(id INTEGER PRIMARY KEY CHECK(id=1),revision INTEGER NOT NULL,json TEXT NOT NULL CHECK(json_valid(json)));
 CREATE TABLE IF NOT EXISTS tests(id TEXT PRIMARY KEY,owner_id TEXT NOT NULL REFERENCES users(id),batch TEXT NOT NULL COLLATE NOCASE,specimen TEXT NOT NULL COLLATE NOCASE,status TEXT NOT NULL,date TEXT NOT NULL,version INTEGER NOT NULL,json TEXT NOT NULL CHECK(json_valid(json)),UNIQUE(batch,specimen));
 CREATE INDEX IF NOT EXISTS tests_owner ON tests(owner_id); CREATE INDEX IF NOT EXISTS tests_date ON tests(date);
 CREATE TABLE IF NOT EXISTS audit_events(seq INTEGER PRIMARY KEY AUTOINCREMENT,id TEXT NOT NULL UNIQUE,category TEXT NOT NULL,json TEXT NOT NULL CHECK(json_valid(json)),previous_hash TEXT NOT NULL,hash TEXT NOT NULL);
 CREATE TRIGGER IF NOT EXISTS audit_no_update BEFORE UPDATE ON audit_events BEGIN SELECT RAISE(ABORT,'Audit events are append-only'); END;
 CREATE TRIGGER IF NOT EXISTS audit_no_delete BEFORE DELETE ON audit_events BEGIN SELECT RAISE(ABORT,'Audit events are append-only'); END;`);
 this.db.prepare('INSERT OR IGNORE INTO app_state(id,revision,json) VALUES(1,0,?)').run(JSON.stringify(initialState()));
 if(this.db.prepare('SELECT count(*) AS n FROM users').get().n===0){const legacy=path.join(path.dirname(this.filename),'users.json');if(existsSync(legacy)){const data=JSON.parse(readFileSync(legacy,'utf8'));if(!Array.isArray(data.users)||!Array.isArray(data.audit))throw Error('Legacy account store is invalid.');this.writeAccounts(data);}}
 }
 transaction(callback){this.db.exec('BEGIN IMMEDIATE');try{const result=callback();this.db.exec('COMMIT');return result;}catch(e){this.db.exec('ROLLBACK');throw e;}}
 append(category,event){const id=event.id||randomUUID();if(this.db.prepare('SELECT id FROM audit_events WHERE id=?').get(id))return;const previous=this.db.prepare('SELECT hash FROM audit_events ORDER BY seq DESC LIMIT 1').get()?.hash||'GENESIS';const json=JSON.stringify({...event,id});const fingerprint=hash(previous+'\n'+category+'\n'+json);this.db.prepare('INSERT INTO audit_events(id,category,json,previous_hash,hash) VALUES(?,?,?,?,?)').run(id,category,json,previous,fingerprint);}
 accountStore(){return {read:async()=>({users:this.users(),audit:this.events('account')}),write:async data=>this.writeAccounts(data)};}
 users(){return this.db.prepare('SELECT json FROM users ORDER BY rowid').all().map(r=>JSON.parse(r.json));}
 writeAccounts(data){this.transaction(()=>{const upsert=this.db.prepare('INSERT INTO users(id,login_id,email,role,active,json) VALUES(?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET login_id=excluded.login_id,email=excluded.email,role=excluded.role,active=excluded.active,json=excluded.json');for(const u of data.users)upsert.run(u.id,u.loginId,u.email,u.role,u.active&&!u.deletedAt?1:0,JSON.stringify(u));for(const e of [...data.audit].reverse())this.append('account',e);});}
 events(category){return this.db.prepare('SELECT json FROM audit_events WHERE category=? ORDER BY seq DESC').all(category).map(r=>JSON.parse(r.json));}
 state(){const row=this.db.prepare('SELECT revision,json FROM app_state WHERE id=1').get();const config=JSON.parse(row.json);return {...config,records:this.db.prepare('SELECT json FROM tests ORDER BY rowid DESC').all().map(r=>JSON.parse(r.json)),audit:this.events('lab'),revision:row.revision};}
 save(next,expectedRevision,events){return this.transaction(()=>{const rev=this.db.prepare('SELECT revision FROM app_state WHERE id=1').get().revision;if(rev!==expectedRevision){const e=Error('Another user saved changes. Refresh and retry.');e.status=409;throw e;}const statement=this.db.prepare('INSERT INTO tests(id,owner_id,batch,specimen,status,date,version,json) VALUES(?,?,?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET batch=excluded.batch,specimen=excluded.specimen,status=excluded.status,date=excluded.date,version=excluded.version,json=excluded.json');for(const r of next.records)statement.run(r.id,r.testedBy,r.batch,r.specimen,r.status,r.date,r.version,JSON.stringify(r));const {records,audit,...config}=next;delete config.revision;this.db.prepare('UPDATE app_state SET revision=?,json=? WHERE id=1').run(rev+1,JSON.stringify(config));for(const e of events)this.append('lab',e);return rev+1;});}
 verify(){let previous='GENESIS';for(const e of this.db.prepare('SELECT category,json,previous_hash,hash FROM audit_events ORDER BY seq').all()){if(e.previous_hash!==previous||hash(previous+'\n'+e.category+'\n'+e.json)!==e.hash)throw Error('Audit hash chain verification failed.');previous=e.hash;}if(this.db.prepare('PRAGMA integrity_check').get().integrity_check!=='ok')throw Error('Database integrity check failed.');return true;}
 revision(){return this.db.prepare('SELECT revision FROM app_state WHERE id=1').get().revision;}
 health(){this.db.prepare('SELECT 1').get();return true;}
 close(){this.db.close();}
}
