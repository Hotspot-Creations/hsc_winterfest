// Browser fixture only. Excluded from fxmanifest.
const catalog = [
  ['Scavenger','Scavenger Hunt','collect','Search the festival for lost parcels.'],
  ['Deliveries','Santa’s Delivery Service','delivery','Collect parcels and take them to their recipients.'],
  ['Heist','Christmas Heist','story','Follow the clues in order.'],
  ['Fair','Winterfest Fair','fair','Try trivia, a number game or the Lucky Wheel.'],
  ['Puzzles','Puzzle Trail','story','Solve each clue to reveal the next.'],
  ['Reindeer','Missing Reindeer','collect','Find the missing reindeer.'],
  ['Charity','Charity Drive','charity','Donate at a station.'],
  ['Advent','Advent Calendar','advent','Open a daily door.'],
  ['Racing','Holiday Racing','race','Choose a course and drive to the start.'],
  ['Workshop','Toy Workshop','workshop','Build toys at the workbench.'],
  ['Photos','Photo Challenge','collect','Take photos at the marked spots.'],
  ['Rescues','Christmas Rescues','rescue','Check in at dispatch.'],
  ['Celebration','Grand Celebration','celebration','Join the crowd during the fireworks.']
].map(([key,title,kind,description])=>({key,title,kind,description}));
const modules = Object.fromEntries(['Scavenger','Heist','Puzzles','Reindeer'].map(key=>[key,{completed:true}]));
const mock = {
  catalog,mission:true,tutorial:true,featured:['Fair','Deliveries','Racing'],
  adventConfig:{startDay:1,endDay:24,shop:[{id:'cash500',label:'Holiday Cash · $500',tickets:100}]},
  charityConfig:{minimum:50,maximum:5000,presets:[100,500],items:[{label:'Water',id:'water',maxQuantity:20}]},
  maps:{activities:{Photos:{available:false,reason:'The photo location is offline. Try another activity.'}}}
};
const dashboard = {
  ok:true,passport:{ok:true,modules,spirit:385,tickets:125,globalSpirit:8270,spiritGoal:10000},
  advent:{ok:true,year:2026,day:11,active:true,claims:{1:true,2:true},tickets:125,catchUp:true,canShop:true},
  charity:{ok:true,total:31250,myTotal:500,goal:100000,canDonate:true,money:true,inventory:true}
};
function simulate(endpoint,data){
  switch(endpoint){
    case 'wfDashboard':return dashboard;
    case 'wfMission':
      if(data.action==='state')return {ok:true,started:true,chapter:1,title:'Inspect the empty sleigh',description:'Look for signs of what happened to Santa.',id:'c1_02_sleigh'};
      break;
    case 'wfActivity':{
      const info=catalog.find(x=>x.key===data.name);
      const labels={Fair:['Holiday trivia','Guess a number','Lucky Wheel'],Deliveries:['Pick up parcels'],Workshop:['Assemble a toy'],Rescues:['Dispatch'],Celebration:['Festival grounds']};
      const nodes=(labels[data.name]||[info.title]).map((label,i)=>({id:String(i),label}));
      return {ok:true,info:{...info,nodes},progress:modules[data.name]||{}};
    }
    case 'hscwf_tour_bootstrap':return {ready:true,tourSeen:!location.search.includes('tutorial')||seen,autoOffer:true};
    case 'hscwf_tour_finish':seen=true;return {ok:true};
  }
  return {ok:false,message:endpoint==='wfAction'||data.action==='interact'?'Too far away. Visit the objective in game.':'Preview only. Open Winterfest in game to use this action.'};
}
let seen=false;
window.fixture={mock,simulate};
