import {createApplication} from './app-server.mjs';
import {readConfig} from './config.mjs';
const config=readConfig();
if(!config.production || config.provider!=='sqlserver'||!config.sql.authentication) throw Error('Azure requires production mode and Azure SQL managed identity.');
const {server,repo}=await createApplication(config);
server.listen(config.port,'0.0.0.0',()=>console.log('IFGL Lab Register ready'));
for(const signal of ['SIGINT','SIGTERM'])process.once(signal,()=>server.close(async()=>{await repo.close();process.exit(0)}));
