// The finance rules use integer minor units. The Qt bridge supplies exact FX conversion and local date formatting.
if (!Array.prototype.at) Array.prototype.at=function(i){return this[i<0?this.length+i:i];};
if (!Array.prototype.flatMap) Array.prototype.flatMap=function(fn){return [].concat.apply([],this.map(fn));};
if (!Object.fromEntries) Object.fromEntries=function(values){const result={};for(const pair of values)result[pair[0]]=pair[1];return result;};
const currencies = ['LKR','USD','EUR','GBP','AUD','CAD','INR','JPY','CHF','SGD','AED','NZD','CNY','HKD','SEK','NOK','SAR','KWD','BHD'];
const types = ['Income','Expense','Transfer','Refund','Adjustment','Repayment'];
const expenseTypes = ['Fixed','Variable','One-time','Savings'];
const frequencies = ['Daily','Weekly','Biweekly','Monthly','Quarterly','Yearly','Custom'];
const priorities = ['Essential','Important','Optional'];
const accountTypes = ['Cash','Bank account','Savings account','Current account','Credit card','Digital wallet','Investment account','Other asset','Liability account'];


const id = () => native.uuid();
function decimal(value, precision = 2, negative = false) {
  const s = native.normalizeNumber(String(value ?? ''));
  if (!new RegExp('^' + (negative ? '-?' : '') + '\\d{1,10}(?:\\.\\d{1,' + precision + '})?$').test(s)) throw Error('Enter a valid amount with at most ' + precision + ' decimal places.');
  const [whole, fraction = ''] = s.replace(/^-/, '').split('.');
  return Number(whole + fraction.padEnd(precision, '0')) * (s.startsWith('-') ? -1 : 1);
}
const units = c => c === 'JPY' ? 0 : ['KWD','BHD'].includes(c) ? 3 : 2;
function amount(value, currency, negative = false) {
  if (!units(currency)) {
    const normalized=native.normalizeNumber(String(value));
    if (!new RegExp(negative ? '^-?\\d{1,10}$' : '^\\d{1,10}$').test(normalized)) throw Error('Enter a whole currency amount.');
    return Number(normalized);
  }
  return decimal(value, units(currency), negative);
}
const raw = (n,c = 'LKR') => (n / 10 ** units(c)).toFixed(units(c));
const money = (n,c = 'LKR',locale='') => native.money(n,c,units(c),locale);
function convert(n, rate, source, base) {
  if(source === base) return n;
  return native.convert(n,rate,units(source),units(base));
}
function shiftMonth(month, offset) {
  const [y,m] = month.split('-').map(Number);
  const x = y * 12 + m - 1 + offset;
  return String(Math.floor(x/12)).padStart(4,'0') + '-' + String(x%12+1).padStart(2,'0');
}
function days(y,m) { const d=new Date(0); d.setUTCFullYear(y,m,0);return d.getUTCDate(); }
function validDate(s) {
  if (!/^\d{4}-(0[1-9]|1[0-2])-([0-2]\d|3[01])$/.test(s ?? '')) return false;
  const [y,m,d] = s.split('-').map(Number);
  return y > 0 && d > 0 && d <= days(y,m);
}
function validMonth(m) { return validDate(m + '-01'); }
function financialMonth(date, start = 1) {
  const month = date.slice(0,7);
  return Number(date.slice(8,10)) < start ? shiftMonth(month,-1) : month;
}
function monthBounds(month, start = 1) {
  const day = String(start).padStart(2,'0');
  return [month + '-' + day, shiftMonth(month,1) + '-' + day];
}
const text = (s,max=160) => String(s ?? '').trim().slice(0,max);
const must = (test,message) => { if(!test) throw Error(message); };
const get = (items,key) => items.find(x => x.id === key);
const pick = (value, opts, label) => { must(opts.includes(value),'Choose a valid ' + label + '.'); return value; };
const date = (s,optional=false) => { if(!s && optional) return ''; must(validDate(s),'Enter a valid date.'); return s; };
const monthKey = s => { must(validMonth(s),'Choose a valid month.'); return s; };
const whole = (v,min,max,label) => { const n = Number(v); must(Number.isInteger(n)&&n>=min&&n<=max,'Enter a valid ' + label + '.'); return n; };
const safeRate = value => { const n = decimal(value,6); must(n>0 && n<=100000000000,'Enter a positive exchange rate, up to 100,000.'); return n; };
const baseRate = (c,s,value) => c === s.settings.currency ? 1000000 : safeRate(value);
const named = s => { const n=text(s,100); must(n,'Enter a name.'); return n; };
const key = s => { const n=text(s,70); must(!n || /^[\w-]+$/.test(n),'Invalid record identifier.'); return n; };
const entryId = (rows,v) => { const k=key(v); must(!k || get(rows,k),'This record no longer exists.'); return k || id(); };
const upsert = (rows,item) => { const ix=rows.findIndex(x => x.id===item.id); if(ix<0) rows.push(item); else rows[ix]=item; return item; };
const tags = v => [...new Set(text(v,10200).split(',').map(x=>text(x,500)).filter(Boolean))].slice(0,20);
const positive = (value,c) => { const n=amount(value,c); must(n>0,'Enter an amount above zero.'); return n; };
const categories = {
  Expense:['Housing','Utilities','Food & Groceries','Transportation','Healthcare','Shopping','Entertainment','Education','Insurance','Subscriptions','Family','Travel','Personal Care','Loan Interest','Other Expenses'],
  Income:['Salary','Freelance','Business Income','Investment Income','Interest','Gifts','Other Income']
};
const colors = ['#536ce8','#078567','#a76421','#ab4c80','#564bbb','#53768d'];
const categoryColors = ['#58e299','#49bddc','#efb059','#c69aeb','#e9d368','#fa8678','#7eddd1','#e19bdb'];
const iconNames = ['wallet','bank','cash','card','chart','target','tag','calendar','bolt','heart','bag','home','food','bus','video','education','gift','wifi','phone','cart'];
function empty() {
  return {version:1,settings:{name:'',currency:'LKR',locale:'en-LK',theme:'system',timezone:'Asia/Colombo',start:1,reminders:true,lead:7},
    accounts:[],transactions:[],categories:Object.entries(categories).flatMap(([type,names])=>names.map((name,i)=>({id:id(),name,type,parent:'',color:colors[i%colors.length],icon:'tag',archived:false}))),
    plans:[],rules:[],budgets:[],goals:[],loans:[],savedTags:[],history:[],demo:false};
}
const plansFor = (s,m) => s.plans.filter(p=>p.month===m);
function planFor(s,m,planId='') {
  return s.plans.find(p=>p.month===m&&(!planId||p.id===planId));
}
function previousPlan(s,p) {
  return plansFor(s,shiftMonth(p.month,-1)).find(plan=>plan.name.toLowerCase()===p.name.toLowerCase());
}
const dayFor = s => native.today(s.settings.timezone);
function transactionBase(s,t) { return convert(t.amount,t.rate,t.currency,s.settings.currency); }
function actualAmount(s,t) {
  if(t.type==='Expense') return transactionBase(s,t);
  if(t.type==='Refund') return -transactionBase(s,t);
  if(t.type==='Repayment' && get(s.loans,t.loan)?.direction!=='Owed to me') return convert(t.interest,t.rate,t.currency,s.settings.currency);
  return 0;
}
function accountBalance(s, account, through='9999-12-31') {
  if(account.opened&&through<account.opened)return 0;
  return s.transactions.reduce((total,t)=>{
    if(t.date>through) return total;
    if(t.type==='Repayment' && get(s.loans,t.loan)?.direction==='Owed to me'){
      if(t.account===account.id) return total-t.amount+t.interest;
      if(t.to===account.id) return total+t.received+t.interest;
      return total;
    }
    if(t.to===account.id && (t.type==='Transfer'||t.type==='Repayment')) return total+t.received;
    if(t.account!==account.id) return total;
    return total+(['Income','Refund','Adjustment'].includes(t.type)?t.amount:-t.amount);
  },account.opening);
}
function worth(s, through='9999-12-31') {
  const out={assets:0,liabilities:0,net:0,available:0};
  for(const a of s.accounts) {
    const value=convert(accountBalance(s,a,through),a.rate,a.currency,s.settings.currency);
    if(value>=0) out.assets+=value; else out.liabilities-=value;
    if(!a.archived && !['Credit card','Liability account','Investment account','Other asset'].includes(a.type)) out.available+=value;
  }
  out.net=out.assets-out.liabilities;
  return out;
}
function range(s,from,to,category='',account='') {
  const rows=s.transactions.filter(t=>t.date>=from && t.date<=to && (!category||t.category===category) && (!account||t.account===account||t.to===account));
  const out={income:0,expenses:0,net:0,unplanned:0,groups:{},rows};
  for(const t of rows){
    if(t.type==='Income') out.income+=transactionBase(s,t);
    if(t.type==='Repayment' && get(s.loans,t.loan)?.direction==='Owed to me') out.income+=convert(t.interest,t.rate,t.currency,s.settings.currency);
    const used=actualAmount(s,t);
    out.expenses+=used;
    if(!t.plan && !get(s.transactions,t.refundOf)?.plan) out.unplanned+=used;
    if(used) out.groups[t.category||'none']=(out.groups[t.category||'none']||0)+used;
  }
  out.net=out.income-out.expenses;
  return out;
}
function monthTotals(s,m,cat='',acct='') {
  const [start,end]=monthBounds(m,s.settings.start);
  const previous=new Date(end+'T00:00:00Z'); previous.setUTCDate(previous.getUTCDate()-1);
  return range(s,start,previous.toISOString().slice(0,10),cat,acct);
}
function expectedPlanIncome(plan) {
  return plan ? plan.salary+plan.additional+(plan.income||[]).reduce((total,entry)=>total+entry.amount,0) : 0;
}
function linkedIncome(s,through='9999-12-31'){
  const received=new Map();
  for(const t of s.transactions){
    if(t.type==='Income'&&t.incomePlan&&t.date<=through)
      received.set(t.incomePlan,(received.get(t.incomePlan)||0)+transactionBase(s,t));
  }
  return received;
}
function incomeProgress(p,receipts){
  let received=0, remaining=p.salary+p.additional;
  for(const entry of p.income||[]){
    const amount=receipts.get(entry.id)||0;
    received+=amount;
    remaining+=Math.max(0,entry.amount-amount);
  }
  return {received,remaining};
}
function planMetrics(s,p,now=dayFor(s),actual=monthTotals(s,p?.month||financialMonth(now,s.settings.start))) {
  const month=p?.month||financialMonth(now,s.settings.start);
  const result={available:0,expected:0,projected:0,allocations:0,afterSavings:0,remainingAllocations:0,commitments:0,updated:0,actual:actual.expenses,
    income:actual.income,unplanned:actual.unplanned,remainingIncome:0,groups:Object.fromEntries(expenseTypes.map(t=>[t,{expected:0,actual:0}])),items:[]};
  if(!p) return result;
  const income=expectedPlanIncome(p);
  result.available=p.opening+income;
  const currentMonth=financialMonth(now,s.settings.start);
  const receipts=p.income?.length?linkedIncome(s,month===currentMonth?now:undefined):new Map();
  const linked=incomeProgress(p,receipts);
  const unallocated=actual.rows.reduce((total,t)=>t.type==='Income'&&t.incomePlan?total-transactionBase(s,t):total,actual.income);
  result.remainingIncome=month<currentMonth?0:Math.max(0,linked.remaining-unallocated);
  for(const x of p.items) {
    const tx=s.transactions.filter(t=>t.plan===x.id || (t.type==='Refund'&&get(s.transactions,t.refundOf)?.plan===x.id));
    const goal=get(s.goals,x.goal);
    const contributions=(goal?.contributions||[]).filter(c=>c.plan===x.id);
    const net=x.type==='Savings'?contributions.reduce((a,c)=>a+c.amount,0):tx.reduce((a,t)=>a+(t.type==='Repayment'?transactionBase(s,t):actualAmount(s,t)),0);
    const paymentDates=[...tx.filter(t=>['Expense','Repayment'].includes(t.type)).map(t=>t.date),...contributions.filter(c=>c.amount>0).map(c=>c.date)].sort();
    const remaining=x.cancelled?0:Math.max(x.expected-net,0);
    const status=x.cancelled?'Cancelled':remaining===0?'Paid':x.due&&x.due<now?'Overdue':net>0?'Partially paid':'Pending';
    result.items.push(Object.assign({},x,{actual:net,remaining,status,paymentDate:paymentDates.at(-1)||'',linked:tx.map(t=>t.id),variance:net-x.expected}));
    if(x.cancelled) continue;
    result.groups[x.type].expected+=x.expected;
    result.groups[x.type].actual+=net;
    if(x.type==='Savings'){
      result.allocations+=x.expected;result.remainingAllocations+=remaining;
    }else{
      result.expected+=x.expected;result.commitments+=remaining;
    }
  }
  result.projected=result.available-result.expected;
  result.afterSavings=result.projected-result.allocations;
  result.updated=(month===currentMonth?worth(s,now).available:month>currentMonth?p.opening+linked.received:worth(s,now).available)+result.remainingIncome-result.commitments;
  return result;
}
function monthPlanMetrics(s,m,plans,actual,now) {
  if(!plans.length)return planMetrics(s,null,now,actual);
  if(plans.length===1)return planMetrics(s,plans[0],now,actual);
  const combined={month:m,opening:0,salary:0,additional:0,income:[],items:[]};
  for(const plan of plans){
    combined.opening+=plan.opening;
    combined.salary+=plan.salary;
    combined.additional+=plan.additional;
    combined.income.push(...(plan.income||[]));
    combined.items.push(...plan.items);
  }
  return planMetrics(s,combined,now,actual);
}
function separatePlanMetrics(p,monthSummary,byId,receipts) {
  const income=expectedPlanIncome(p), linked=incomeProgress(p,receipts);
  const summary={available:p.opening+income,forecastFunds:p.opening+linked.received+linked.remaining,
    expected:0,allocations:0,actual:0,commitments:0,
    remainingIncome:linked.remaining,unplanned:monthSummary.unplanned,
    items:p.items.map(item=>byId.get(item.id)),
    groups:Object.fromEntries(expenseTypes.map(type=>[type,{expected:0,actual:0}]))};
  for(const item of summary.items){
    if(item.cancelled)continue;
    summary.groups[item.type].expected+=item.expected;
    summary.groups[item.type].actual+=item.actual;
    if(item.type==='Savings')summary.allocations+=item.expected;
    else {
      summary.expected+=item.expected;
      summary.actual+=item.actual;
      summary.commitments+=item.remaining;
    }
  }
  summary.projected=summary.available-summary.expected;
  summary.afterSavings=summary.projected-summary.allocations;
  summary.updated=summary.forecastFunds-summary.actual-summary.commitments;
  return summary;
}
function addDays(date,n){const d=new Date(date+'T00:00:00Z');d.setUTCDate(d.getUTCDate()+n);return d.toISOString().slice(0,10);}
function deltaDays(a,b){return Math.round((Date.parse(a)-Date.parse(b))/86400000);}
function occurs(r,d){
  if(r.paused || r.cancelled || d<r.start || (r.end&&d>r.end) || r.skips.includes(d)) return false;
  const dd=deltaDays(d,r.start);
  const interval={Daily:1,Weekly:7,Biweekly:14,Custom:r.interval}[r.frequency];
  if(interval) return dd%interval===0;
  const [y,m,day]=d.split('-').map(Number);
  const [sy,sm,sd]=r.start.split('-').map(Number);
  const months=(y-sy)*12+m-sm;
  return months%({Monthly:1,Quarterly:3,Yearly:12}[r.frequency])===0 && day===Math.min(sd,days(y,m));
}
function upcoming(s,from=dayFor(s),count=45){
  const found=[];
  for(let i=0;i<count;i++){const d=addDays(from,i);for(const rule of s.rules) if(occurs(rule,d)) found.push({rule,date:d});}
  return found;
}
function expenseHistory(s,x,m){
  const matches=(t)=>x.category?t.category===x.category:t.name.toLowerCase()===x.name.toLowerCase();
  const history=[1,2,3].map(n=>monthTotals(s,shiftMonth(m,-n)).rows.filter(matches).reduce((total,t)=>total+actualAmount(s,t),0));
  const nonzero=history.filter(n=>n!==0);
  const average=nonzero.length?native.convert(nonzero.reduce((a,n)=>a+n,0),Math.round(1000000/nonzero.length),0,0):0;
  return {previous:history[0],average,suggested:Math.max(0,average||history[0]||x.expected)};
}
function usedOccurrences(s,p){
  const plans=plansFor(s,p.month).filter(plan=>plan.id!==p.id).concat([p]);
  return new Set(plans.flatMap(plan=>plan.items.map(item=>item.occurrence).concat(plan.excluded)));
}
function generate(s,p,previous=previousPlan(s,p),includeRules=true){
  const [a,b]=monthBounds(p.month,s.settings.start);
  const already=usedOccurrences(s,p);
  for(const {rule:r,date:d} of includeRules?upcoming(s,a,deltaDays(b,a)):[]){
    if(r.kind==='Transaction'&&r.postType==='Income')continue;
    const marker=r.id+':'+d;
    if(already.has(marker)) continue;
    const prior=previous?.items.find(x=>x.rule===r.id);
    const expected=r.type==='Variable'?expenseHistory(s,prior||r,p.month).suggested:r.expected;
    p.items.push({id:id(),rule:r.id,occurrence:marker,name:r.name,type:r.type,expected,category:r.category,account:r.account,
      due:d,priority:r.priority,notes:r.notes,cancelled:false,goal:''});
  }
  if(previous){
    for(const x of previous.items.filter(x=>['Fixed','Variable'].includes(x.type)&&!x.rule&&!x.cancelled)){
      const lineage=x.lineage||x.id;
      const marker='carry:'+lineage;
      if(already.has(marker)||p.items.some(i=>i.lineage===lineage))continue;
      let due='';
      if(x.due){
        const [oldStart]=monthBounds(previous.month,s.settings.start);
        const target=addDays(a,deltaDays(x.due,oldStart));
        due=target<b?target:addDays(b,-1);
      }
      p.items.push(Object.assign({},x,{id:id(),lineage,occurrence:marker,
        expected:x.type==='Variable'?expenseHistory(s,x,p.month).suggested:x.expected,due}));
    }
  }
}
function budgetMetrics(s,b) {
  const spent=monthTotals(s,b.month).groups[b.category]||0;
  let carry=0;
  let m=shiftMonth(b.month,-1);
  for(let depth=0;b.rollover&&depth<120;depth++,m=shiftMonth(m,-1)){
    const prior=s.budgets.find(x=>x.month===m&&x.category===b.category); if(!prior)break;
    carry+=prior.limit-(monthTotals(s,m).groups[b.category]||0);
    if(!prior.rollover)break;
  }
  carry=Math.max(0,carry);
  return {spent,carry,available:b.limit+carry,remaining:b.limit+carry-spent};
}
const saved = g => g.opening + g.contributions.reduce((a,x)=>a+x.amount,0);
const outstanding = l => l.principal-l.payments.reduce((a,x)=>a+x.principal,0);
function accountFor(s,k, optional=false) {
  if(!k&&optional) return null;
  const a=get(s.accounts,k); must(a,'Choose an account.'); return a;
}
function categoryFor(s,k,type){
  if(!k) return '';
  const c=get(s.categories,k);
  must(c && (!type||c.type===type),'Choose a category that matches this transaction.');
  return c.id;
}
function planned(s,k){
  const plan=s.plans.find(p=>!!get(p.items,k));
  return plan&&Object.assign({},get(plan.items,k),{month:plan.month,planId:plan.id});
}
function plannedIncome(s,k){
  const plan=s.plans.find(p=>!!get(p.income||[],k));
  return plan&&get(plan.income,k);
}
function findPlan(s,v,itemId=''){
  const month=monthKey(v.month);
  const candidates=plansFor(s,month).filter(p=>(!v.planId||p.id===v.planId)&&(!itemId||!!get(p.items,itemId)));
  must(candidates.length===1,candidates.length?'Choose which monthly plan to update.':'This monthly plan or expense no longer exists.');
  return candidates[0];
}
function checkPlanName(s,month,name,except=''){
  must(!plansFor(s,month).some(p=>p.id!==except&&p.name.toLowerCase()===name.toLowerCase()),'A plan with this name already exists in this month.');
  return name;
}
function defaultPlanName(s,month){
  const used=new Set(plansFor(s,month).map(p=>p.name.toLowerCase()));
  const previous=used.size?[]:plansFor(s,shiftMonth(month,-1));
  if(previous.length===1)return previous[0].name;
  let name='Monthly plan';
  for(let i=2;used.has(name.toLowerCase());i++)name='Monthly plan '+i;
  return name;
}
function newPlan(s,m,name=defaultPlanName(s,m)){
  return {id:id(),name,month:m,status:'Draft',opening:0,salary:0,additional:0,income:[],items:[],excluded:[],finalizedAt:''};
}
function tx(s,v,importNew=false) {
  const tId=importNew&&v.id?key(v.id):entryId(s.transactions,v.id);
  const kind=pick(v.type,types,'transaction type');
  const a=accountFor(s,v.account);
  const b=['Transfer','Repayment'].includes(kind)?accountFor(s,v.to):null;
  const interest=kind==='Repayment'?amount(v.interest||'0',a.currency):0;
  const qty=kind==='Adjustment'?amount(v.amount,a.currency,true):positive(v.amount,a.currency);
  let loan='';
  if(kind==='Repayment'){
    const l=get(s.loans,v.loan); must(l,'Choose a loan for this repayment.');
    must(l.account && (l.direction==='Owed by me'?l.account===b.id:l.account===a.id),'Use the loan account as the liability or receivable side of the repayment.');
    loan=l.id;
  }
  if(b) must(a.id!==b.id,'Choose two different accounts.');
  must(interest<qty||kind!=='Repayment','Interest must be below the payment amount.');
  const received=b?(a.currency===b.currency?qty-interest:positive(v.received,b.currency)):0;
  const d=date(v.date);
  must((!a.opened||d>=a.opened)&&(!b?.opened||d>=b.opened),'The transaction date is earlier than the account opening date.');
  const plan=v.plan?planned(s,v.plan):null;
  if(v.plan) {
    const current=get(s.transactions,tId);
    const keptLink=current?.plan===v.plan&&current.type===kind;
    must(plan&&(!plan.cancelled||keptLink)&&plan.type!=='Savings'&&['Expense','Repayment'].includes(kind),'Choose an active expense to link this payment.');
  }
  if(v.incomePlan)must(kind==='Income'&&plannedIncome(s,v.incomePlan),'Choose a planned income entry to link this income.');
  const source=v.refundOf?get(s.transactions,v.refundOf):null;
  if(v.refundOf) must(kind==='Refund'&&source?.type==='Expense'&&source.currency===a.currency,'Choose an original expense in the same currency.');
  if(source){
    const existing=s.transactions.filter(t=>t.id!==tId&&t.refundOf===source.id).reduce((n,t)=>n+t.amount,0);
    must(qty+existing<=source.amount,'Refunds exceed the original expense.');
  }
  const childRefunds=s.transactions.filter(t=>t.refundOf===tId);
  must(!childRefunds.length || (kind==='Expense'&&childRefunds.every(t=>t.currency===a.currency)&&childRefunds.reduce((n,t)=>n+t.amount,0)<=qty),'This change conflicts with refunds linked to the transaction.');
  if(loan){
    const l=get(s.loans,loan);
    const recorded=l.payments.filter(x=>x.transaction!==tId).reduce((n,x)=>n+x.principal,0);
    must(a.currency===s.settings.currency && b.currency===s.settings.currency && recorded+qty-interest<=l.principal,'Repayments must use base-currency accounts and fit the remaining principal.');
  }
  const time=text(v.time,10);
  must(!time||/^([01]\d|2[0-3]):[0-5]\d$/.test(time),'Enter a time in HH:MM format.');
  const occurrence=text(v.occurrence,130);
  if(occurrence) must(!s.transactions.some(t=>t.id!==tId&&t.occurrence===occurrence),'This scheduled transaction already exists.');
  const attachments=Array.isArray(v.attachments)?v.attachments.slice(0,5).map(f=>{
    must(typeof f.data==='string'&&/^[A-Za-z0-9+/=]+$/.test(f.data)&&f.data.length<=270000,'Attachments must be at most 200 KB each.');
    return {name:named(f.name),data:f.data};
  }):get(s.transactions,tId)?.attachments||[];
  const record={id:tId,name:named(v.name),type:kind,amount:qty,account:a.id,to:b?.id||'',received,
    currency:a.currency,rate:baseRate(a.currency,s,v.rate),interest,date:d,time,
    category:source?.category||categoryFor(s,v.category,kind==='Income'?'Income':['Expense','Refund','Repayment'].includes(kind)?'Expense':null),
    description:text(v.description,1000),notes:text(v.notes,2000),tags:tags(v.tags),attachments,plan:plan?.id||'',refundOf:source?.id||'',loan,occurrence};
  if(v.incomePlan)record.incomePlan=v.incomePlan;
  return record;
}
function saveTransaction(s,v,importNew=false){
  const next=tx(s,v,importNew);
  for(const loan of s.loans)loan.payments=loan.payments.filter(p=>p.transaction!==next.id);
  upsert(s.transactions,next);
  const loan=get(s.loans,next.loan);
  if(loan) loan.payments.push({id:id(),date:next.date,principal:next.amount-next.interest,interest:next.interest,transaction:next.id});
  return next;
}
function deleteTransaction(s,k){
  const removed=get(s.transactions,k);
  must(removed,'This transaction no longer exists.');
  must(!s.transactions.some(t=>t.refundOf===k),'Remove the linked refunds first.');
  if(removed.occurrence){
    const [ruleId,d]=removed.occurrence.split(':');
    const rule=get(s.rules,ruleId);
    if(rule&&!rule.skips.includes(d))rule.skips.push(d);
  }
  s.transactions=s.transactions.filter(t=>t.id!==k);
  for(const l of s.loans) l.payments=l.payments.filter(p=>p.transaction!==k);
}
function referencedCategories(s) {
  const result = new Set();
  for (const records of [s.transactions, s.budgets, s.rules]) {
    for (const record of records) {
      if (record.category) result.add(record.category);
    }
  }
  for (const plan of s.plans) {
    for (const item of plan.items) {
      if (item.category) result.add(item.category);
    }
  }
  for (const category of s.categories) {
    if (category.parent) result.add(category.parent);
  }
  return result;
}
function accountInUse(s,k){
  return s.transactions.some(t=>t.account===k||t.to===k)||s.rules.some(r=>r.account===k)
    ||s.goals.some(g=>g.account===k)||s.loans.some(l=>l.account===k)||s.plans.some(p=>p.items.some(x=>x.account===k));
}
function linkedPlanItems(s){
  return new Set(s.transactions.map(t=>t.plan).concat(s.goals.flatMap(g=>g.contributions.map(c=>c.plan))));
}
function tagNames(s){
  return [...new Set((s.savedTags||[]).concat(s.transactions.flatMap(t=>t.tags)))];
}
function removeRecord(s,table,k){
  must(get(s[table],k),'This record no longer exists.');
  if(table==='accounts')must(!accountInUse(s,k),'Archive this account to retain its financial history.');
  if(table==='categories')must(!referencedCategories(s).has(k),'Archive this category to retain its financial history.');
  if(table==='loans')must(!get(s.loans,k).payments.length,'Remove linked repayments before deleting this loan.');
  if(table==='goals')must(!s.plans.some(p=>p.items.some(x=>x.goal===k))&&!get(s.goals,k).contributions.length,'Archive this goal to retain its contribution and plan history.');
  s[table]=s[table].filter(x=>x.id!==k);
}
function apply(s, action, v={}) {
  const c=s.settings.currency;
  const amt=(n,negative=false)=>amount(n,c,negative);
  switch(action){
    case 'settings':{
      const currency=pick(v.currency,currencies,'currency');
      must(currency===c||!['accounts','transactions','plans','rules','budgets','goals','loans'].some(k=>s[k].length),'Set your base currency before adding financial records.');
      let locale,timezone;
      locale=text(v.locale,40);timezone=text(v.timezone,70);must(native.validPreferences(locale,timezone),'Choose a valid locale and time zone.');
      s.settings={name:text(v.name,80),currency,locale,timezone,theme:pick(v.theme??s.settings.theme??'system',['system','light','dark'],'theme'),
        start:whole(v.start,1,28,'month start day'),reminders:v.reminders===true,lead:whole(v.lead,0,30,'reminder lead time')}; break;
    }
    case 'account':{
      const aId=entryId(s.accounts,v.id); const currency=pick(v.currency,currencies,'currency');
      const old=get(s.accounts,aId);
      const opened=date(v.opened,true), related=s.transactions.filter(t=>t.account===aId||t.to===aId);
      must(!old||old.currency===currency||!related.length,'Keep the currency of accounts with recorded transactions.');
      must(!opened||related.every(t=>t.date>=opened),'Choose an opening date no later than the earliest transaction.');
      upsert(s.accounts,{id:aId,name:named(v.name),type:pick(v.type,accountTypes,'account type'),currency,
        opening:amount(v.opening,currency,true),opened,rate:baseRate(currency,s,v.rate),color:pick(v.color,colors,'color'),icon:pick(v.icon,iconNames,'icon'),
        archived:v.archived===true,reconciled:old?.reconciled||''});break;
    }
    case 'reconcile':{
      const a=accountFor(s,v.id); const d=date(v.date); const expected=amount(v.balance,a.currency,true);
      must(accountBalance(s,a,d)===expected,'The statement balance differs from Ledger. Review the account or record an adjustment.');
      a.reconciled=d; break;
    }
    case 'category':{
      const cid=entryId(s.categories,v.id); const type=pick(v.type,['Income','Expense'],'category type');
      const name=named(v.name); const parent=key(v.parent);
      must(!parent||(parent!==cid&&get(s.categories,parent)?.type===type&&!get(s.categories,parent).parent),'Choose a main category of the same type.');
      must(!parent||!s.categories.some(x=>x.parent===cid),'Move this category’s subcategories first.');
      must(!s.categories.some(x=>x.id!==cid&&x.type===type&&x.parent===parent&&x.name.toLowerCase()===name.toLowerCase()),'This category already exists.');
      const old=get(s.categories,cid);
      must(!old||type===old.type||!referencedCategories(s).has(cid),'Keep the type of a category used in financial records.');
      upsert(s.categories,{id:cid,name,type,parent,color:pick(v.color,colors.concat(categoryColors),'color'),icon:pick(v.icon,iconNames,'icon'),archived:v.archived===true});
      if(!old&&type==='Expense'&&String(v.monthlyLimit??'').trim())
        apply(s,'budget',{month:v.month,category:cid,limit:v.monthlyLimit});
      break;
    }
    case 'categoryArchive': {
      const category = get(s.categories,v.id);
      must(category,'Category not found.');
      must(typeof v.archived==='boolean','Choose whether to archive this category.');
      category.archived = v.archived;
      break;
    }
    case 'categoryMove':{
      const i=s.categories.findIndex(x=>x.id===v.id); must(i>=0,'Category not found.'); const j=i+whole(v.offset,-1,1,'position');
      if(j>=0&&j<s.categories.length) [s.categories[i],s.categories[j]]=[s.categories[j],s.categories[i]];break;
    }
    case 'tag':{
      const previous=String(v.previous||''), name=String(v.name||'').trim();
      const existing=tagNames(s);
      must(name&&name.length<=500&&!/[\r\n,]/.test(name),'Enter a tag of up to 500 characters without commas or line breaks.');
      must(!previous||existing.includes(previous),'This tag no longer exists.');
      if(name===previous) break;
      must(!existing.some(tag=>tag!==previous&&tag.toLowerCase()===name.toLowerCase()),'A tag with this name already exists.');
      s.savedTags=(s.savedTags||[]).filter(tag=>tag!==previous).concat([name]);
      if(previous) for(const t of s.transactions) t.tags=t.tags.map(tag=>tag===previous?name:tag);
      break;
    }
    case 'deleteTag':{
      must(tagNames(s).includes(v.name),'This tag no longer exists.');
      s.savedTags=(s.savedTags||[]).filter(tag=>tag!==v.name);
      for(const t of s.transactions) t.tags=t.tags.filter(tag=>tag!==v.name);
      break;
    }
    case 'transaction': saveTransaction(s,v); break;
    case 'importTransactions':{
      must(Array.isArray(v.rows)&&v.rows.length<=1000,'Import up to 1,000 rows at a time.');
      const rows=[...v.rows].sort((a,b)=>Number(!!a.refundOf)-Number(!!b.refundOf));
      const known=new Map();
      const fp=t=>[t.name,t.date,t.time,t.amount,t.type,t.account,t.to,t.received,t.category].join('\u001f');
      for(const original of rows){
        const r=Object.assign({},original,{plan:planned(s,original.plan)?.id||'',refundOf:known.get(original.refundOf)||get(s.transactions,original.refundOf)?.id||''});
        if(r.id&&get(s.transactions,r.id)){known.set(r.id,r.id);continue;}
        const candidate=tx(s,r,true);
        const existing=s.transactions.find(t=>fp(t)===fp(candidate));
        if(existing){if(r.id)known.set(r.id,existing.id);continue;}
        const saved=saveTransaction(s,candidate.id?Object.assign({},r,{id:candidate.id}):r,true);
        if(r.id)known.set(r.id,saved.id);
      }
      break;
    }
    case 'deleteTransactions':{
      must(Array.isArray(v.ids)&&v.ids.length<=500,'Select up to 500 transactions.');
      const ids=[...new Set(v.ids)];
      ids.sort((a,b)=>Number(!!get(s.transactions,b)?.refundOf)-Number(!!get(s.transactions,a)?.refundOf));
      ids.forEach(k=>deleteTransaction(s,k));break;
    }
    case 'planCreate':{
      const m=monthKey(v.month), before=plansFor(s,m), priorMonth=shiftMonth(m,-1);
      const p=newPlan(s,m,v.name===undefined?defaultPlanName(s,m):checkPlanName(s,m,named(v.name)));
      let previous=previousPlan(s,p);
      if(v.copyFrom||v.copy){
        const prev=v.copyFrom?planFor(s,priorMonth,v.copyFrom):plansFor(s,priorMonth).length===1?planFor(s,priorMonth):null;
        must(prev,'Choose a plan from the previous month to copy.');
        const [oldStart]=monthBounds(prev.month,s.settings.start), [newStart,newEnd]=monthBounds(m,s.settings.start);
        const already=usedOccurrences(s,p);
        const moveDate=due=>{
          if(!due)return '';
          const shifted=addDays(newStart,deltaDays(due,oldStart));
          return shifted>=newEnd?addDays(newEnd,-1):shifted;
        };
        p.salary=prev.salary;p.additional=prev.additional;p.opening=prev.opening;
        p.income=(prev.income||[]).map(entry=>Object.assign({},entry,{id:id(),due:moveDate(entry.due)}));
        for(const x of prev.items.filter(x=>!x.cancelled&&!x.rule)){
          const due=moveDate(x.due);
          const lineage=['Fixed','Variable'].includes(x.type)?x.lineage||x.id:'';
          const occurrence=lineage?'carry:'+lineage:'';
          if(occurrence&&already.has(occurrence))continue;
          p.items.push(Object.assign({},x,{id:id(),due,lineage,occurrence}));
        }
        previous=prev;
      }
      if(!v.blank&&(!before.length||v.copyFrom||v.copy))generate(s,p,previous,!before.length);
      s.plans.push(p);
      if(v.income!==undefined)must(Array.isArray(v.income)&&v.income.length<=100,'Add up to 100 income entries at a time.');
      if(v.expenses!==undefined)must(Array.isArray(v.expenses)&&v.expenses.length<=100,'Add up to 100 expenses at a time.');
      for(const entry of v.income||[])
        apply(s,'planIncome',{month:m,planId:p.id,name:entry.name,amount:entry.amount});
      for(const item of v.expenses||[]){
        let due='';
        if(String(item.day??'').trim()){
          const day=whole(item.day,1,31,'due day');
          const [year,month]=(day<s.settings.start?shiftMonth(m,1):m).split('-').map(Number);
          const capped=Math.min(day,days(year,month));
          due=String(year).padStart(4,'0')+'-'+String(month).padStart(2,'0')+'-'+String(capped).padStart(2,'0');
        }
        apply(s,'planItem',{month:m,planId:p.id,name:item.name,expected:item.amount,type:item.type,priority:'Essential',due});
      }
      break;
    }
    case 'deletePlan':{
      const p=findPlan(s,v);
      must(p.status==='Draft','Revise the finalized plan before deleting it.');
      const linked=linkedPlanItems(s);
      must(!p.items.some(item=>linked.has(item.id)),'Unlink recorded payments and contributions before deleting this plan.');
      const receipts=linkedIncome(s);
      must(!(p.income||[]).some(entry=>receipts.has(entry.id)),'Unlink recorded income before deleting this plan.');
      s.plans=s.plans.filter(plan=>plan!==p);
      break;
    }
    case 'planUpdate':{
      const p=findPlan(s,v);
      must(p.status==='Draft','Revise the finalized plan before editing.');
      if(v.name!==undefined)p.name=checkPlanName(s,p.month,named(v.name),p.id);
      p.opening=amt(v.opening,true);p.salary=amt(v.salary);p.additional=amt(v.additional);break;
    }
    case 'planIncome':{
      const p=findPlan(s,v);
      must(p.status==='Draft','Revise the finalized plan before editing.');
      const entries=p.income||(p.income=[]);
      const due=date(v.due,true);
      must(!due||financialMonth(due,s.settings.start)===p.month,'Choose an expected date within the selected financial month.');
      upsert(entries,{id:entryId(entries,v.id),name:named(v.name),amount:positive(v.amount,c),due});
      break;
    }
    case 'deletePlanIncome':{
      const p=findPlan(s,v);
      must(p.status==='Draft','Revise the finalized plan before editing.');
      const entries=p.income||[];
      must(get(entries,v.id),'This income entry no longer exists.');
      must(!linkedIncome(s).has(v.id),'Unlink recorded income before deleting this entry.');
      p.income=entries.filter(entry=>entry.id!==v.id);
      break;
    }
    case 'planGenerate':{
      const p=findPlan(s,v);must(p.status==='Draft','Revise the finalized plan before editing.');generate(s,p);break;
    }
    case 'planStatus':{
      const p=findPlan(s,v);p.status=pick(v.status,['Draft','Finalized'],'plan status');if(p.status==='Finalized')p.finalizedAt=new Date().toISOString();break;
    }
    case 'planItem':{
      const p=findPlan(s,v,v.id);must(p.status==='Draft','Revise the finalized plan before editing.');
      const k=entryId(p.items,v.id);const old=get(p.items,k);
      const type=pick(v.type,expenseTypes,'expense type');const due=date(v.due,true);
      const goal=type==='Savings'?get(s.goals,v.goal):null;
      if(type==='Savings')must(goal,'Choose a savings goal.');
      must(!old||type===old.type||(!s.transactions.some(t=>t.plan===k)&&!s.goals.some(g=>g.contributions.some(t=>t.plan===k))),'Keep the type of an item with linked payments.');
      const x={id:k,name:named(v.name),type,expected:amt(v.expected),category:categoryFor(s,v.category,'Expense'),account:accountFor(s,v.account,true)?.id||'',
        due,priority:pick(v.priority,priorities,'priority'),notes:text(v.notes,2000),cancelled:!!v.cancelled,goal:goal?.id||'',rule:old?.rule||'',occurrence:old?.occurrence||'',lineage:old?.lineage||''};
      if(v.targetPlanId||(v.target&&v.target!==p.month)){
        must(type==='One-time'&&!old?.rule,'Only manual one-time expenses can be rescheduled.');
        let target;
        if(v.targetPlanId){
          target=get(s.plans,v.targetPlanId);
          must(target&&(!v.target||v.target===target.month),'Choose a destination plan in the requested month.');
        }else{
          const m=monthKey(v.target), candidates=plansFor(s,m);
          must(candidates.length<=1,'Choose a destination plan for this month.');
          target=candidates[0]||newPlan(s,m);
        }
        must(target.id!==p.id&&target.status==='Draft','Choose a different draft plan for this expense.');
        must(!due||financialMonth(due,s.settings.start)===target.month,'Choose a due date in the destination month.');
        if(!get(s.plans,target.id))s.plans.push(target);
        p.items=p.items.filter(i=>i.id!==k);target.items.push(x);
      }else{
        must(!due||financialMonth(due,s.settings.start)===p.month,'Choose a due date within the selected financial month.');
        upsert(p.items,x);
      }break;
    }
    case 'planInline':{
      const p=findPlan(s,v,v.id);const x=get(p.items,v.id);must(x&&p.status==='Draft','Revise the plan before changing an amount.');x.expected=amt(v.expected);break;
    }
    case 'planMove':{
      const p=findPlan(s,v,v.id); const i=p.items.findIndex(x=>x.id===v.id);
      must(i!==-1&&p.status==='Draft','Revise the plan before moving an expense.');
      const group=p.items.map((x,j)=>x.type===p.items[i].type?j:-1).filter(j=>j!==-1);
      const j=group[group.indexOf(i)+whole(v.offset,-1,1,'position')];
      if(j!==undefined)[p.items[i],p.items[j]]=[p.items[j],p.items[i]];break;
    }
    case 'deletePlanItem':{
      const p=findPlan(s,v,v.id);const x=get(p.items,v.id);must(x&&p.status==='Draft','Revise the plan before deleting an expense.');
      must(!linkedPlanItems(s).has(x.id),'Unlink the recorded payments and contributions first.');
      if(x.occurrence)p.excluded.push(x.occurrence);p.items=p.items.filter(i=>i.id!==x.id);break;
    }
    case 'rule':{
      const rid=entryId(s.rules,v.id), old=get(s.rules,rid);
      const start=date(v.start),end=date(v.end,true);
      must(!end||end>=start,'The end date must follow the start date.');
      const kind=pick(v.kind,['Commitment','Bill','Subscription','Transaction','Loan'],'schedule kind');
      const frequency=pick(v.frequency,frequencies,'frequency');
      const postType=kind==='Transaction'?pick(v.postType,['Income','Expense'],'transaction type'):'Expense';
      const scheduledAccount=accountFor(s,v.account,true), auto=kind==='Transaction'&&v.auto===true;
      if(auto) must(scheduledAccount?.currency===c&&!scheduledAccount.archived,'Automatic posting requires an active base-currency account.');
      const expected=amt(v.expected);
      if(auto) must(expected>0,'Enter an automatic transaction amount above zero.');
      upsert(s.rules,{id:rid,name:named(v.name),type:pick(v.type,['Fixed','Variable'],'expense type'),kind,expected,start,end,frequency,
        interval:frequency==='Custom'?whole(v.interval,1,365,'interval'):1,category:categoryFor(s,v.category,postType), account:scheduledAccount?.id||'',
        priority:pick(v.priority,priorities,'priority'),notes:text(v.notes,2000),paused:!!v.paused,cancelled:kind==='Subscription'&&!!v.cancelled,
        auto,postType,autoFrom:auto?(old?.auto===true&&old.start===start&&old.frequency===frequency&&old.expected===expected?(old.autoFrom||dayFor(s)):dayFor(s)):'',
        reminder:whole(v.reminder||0,0,30,'reminder lead time'),trial:date(v.trial,true),skips:old?.skips||[]});break;
    }
    case 'skip':{
      const r=get(s.rules,v.id);must(r,'Schedule not found.');const d=date(v.date);if(!r.skips.includes(d))r.skips.push(d);break;
    }
    case 'budget':{
      const month=monthKey(v.month);const category=categoryFor(s,v.category,'Expense');must(category,'Choose an expense category.');
      const b=s.budgets.find(x=>x.month===month&&x.category===category);
      const bid=entryId(s.budgets,v.id||b?.id);must(!b||b.id===bid,'This category already has a budget for the selected month.');
      const limit=amt(v.limit);must(limit>0,'Enter a spending limit above zero.');
      upsert(s.budgets,{id:bid,month,category,limit,rollover:!!v.rollover});break;
    }
    case 'goal':{
      const gid=entryId(s.goals,v.id),old=get(s.goals,gid);
      const account=accountFor(s,v.account,true);
      must(!account||account.currency===c,'Use a base-currency account for this goal.');
      upsert(s.goals,{id:gid,name:named(v.name),notes:text(v.notes,2000),target:positive(v.target,c),opening:amt(v.opening),
        due:date(v.due,true),account:account?.id||'',color:pick(v.color,colors,'color'),icon:pick(v.icon,iconNames,'icon'),
        priority:pick(v.priority,priorities,'priority'),status:pick(v.status,['Active','Completed','Archived'],'goal status'),contributions:old?.contributions||[]});break;
    }
    case 'contribute':{
      const g=get(s.goals,v.id);must(g,'Savings goal not found.');
      const n=positive(v.amount,c)*(v.kind==='withdraw'?-1:1);must(saved(g)+n>=0,'The withdrawal exceeds saved contributions.');
      const x=v.plan?planned(s,v.plan):null;
      if(v.plan)must(x&&x.goal===g.id&&!x.cancelled,'Choose an allocation linked to this goal.');
      g.contributions.push({id:id(),amount:n,date:date(v.date),notes:text(v.notes,300),plan:x?.id||''});break;
    }
    case 'loan':{
      const lid=entryId(s.loans,v.id),old=get(s.loans,lid);const principal=positive(v.principal,c);
      const account=accountFor(s,v.account,true);
      const direction=pick(v.direction,['Owed by me','Owed to me'],'loan direction');
      must(!account||account.currency===c,'Use a base-currency loan account.');
      must(!old?.payments.length||(principal>=old.principal-outstanding(old)&&account?.id===old.account&&direction===old.direction),'Keep the linked account and principal already repaid.');
      upsert(s.loans,{id:lid,name:named(v.name),type:pick(v.type,['Personal loan','Vehicle loan','Home loan','Credit card debt','Money borrowed','Money lent','Installments'],'loan type'),
        direction,principal,interest:decimal(v.interest||'0',2),next:date(v.next,true),installment:amt(v.installment||'0'),
        frequency:pick(v.frequency,frequencies,'frequency'),account:account?.id||'',notes:text(v.notes,1500),payments:old?.payments||[],rule:old?.rule||''});break;
    }
    case 'scheduleLoan':{
      const l=get(s.loans,v.id);must(l&&l.next&&l.installment&&l.direction==='Owed by me'&&l.frequency!=='Custom','Set a due date, payment amount, and supported repayment frequency first.');
      const r=get(s.rules,l.rule);
      apply(s,'rule',{id:r?.id,name:l.name,start:l.next,kind:'Loan',type:'Fixed',expected:raw(l.installment,c),
        frequency:l.frequency,priority:'Essential',reminder:7,notes:l.notes});
      l.rule=r?.id||s.rules.at(-1).id;break;
    }
    case 'delete':{
      const table=pick(v.table,['accounts','categories','rules','budgets','goals','loans'],'record type');removeRecord(s,table,v.id);break;
    }
    case 'loadDemo':{
      must(!s.savedTags?.length&&!['accounts','transactions','plans','rules','budgets','goals','loans'].some(k=>s[k].length),'Load sample data into an empty workspace.');
      const sample=demo(s.settings);Object.assign(s,sample);break;
    }
    case 'clearDemo':{
      must(s.demo,'This workspace is not marked as sample data.');
      const settings=s.settings;Object.assign(s,empty(),{settings});break;
    }
    default: throw Error('Unknown operation.');
  }
  return s;
}
function postScheduled(s,through=dayFor(s)){
  let posted=0;
  for(const r of s.rules.filter(r=>r.auto&&!r.paused&&!r.cancelled&&r.autoFrom&&!get(s.accounts,r.account)?.archived)){
    const start=r.autoFrom>r.start?r.autoFrom:r.start;
    const first = start < addDays(through,-365) ? addDays(through,-365) : start;
    for(let d=first;d<=through;d=addDays(d,1)){
      if(!occurs(r,d))continue;
      const occurrence=r.id+':'+d;
      if(s.transactions.some(t=>t.occurrence===occurrence))continue;
      const p=s.plans.find(p=>p.items.some(x=>x.occurrence===occurrence&&!x.cancelled));
      const plan=p?.items.find(x=>x.occurrence===occurrence)?.id;
      saveTransaction(s,{name:r.name,type:r.postType,amount:raw(r.expected,s.settings.currency),date:d,account:r.account,category:r.category,occurrence,plan:r.postType==='Expense'?plan:''});posted++;
    }
  }
  return posted;
}
function demo(settings={}){
  const s=empty(); s.settings=Object.assign({},s.settings,settings); s.settings.currency='LKR';
  const m=financialMonth(dayFor(s),s.settings.start);
  const bound=monthBounds(m,s.settings.start);
  const day=n=>addDays(bound[0],n);
  const put=(action,data)=>apply(s,action,data);
  const cat=n=>s.categories.find(c=>c.name===n).id;
  const from=n=>s.accounts.find(a=>a.name===n).id;
  const account=(name,type,opening,icon,color)=>put('account',{name,type,opening,currency:'LKR',icon,color});
  account('Everyday account','Bank account','92450','bank',colors[0]);
  account('Rainy day savings','Savings account','134000','wallet',colors[1]);
  account('Cash wallet','Cash','6250','cash',colors[2]);
  account('Credit card','Credit card','-14500','card',colors[3]);
  const everyday=from('Everyday account'), savings=from('Rainy day savings'), cash=from('Cash wallet');
  const rule=(name,expected,category,offset,type='Fixed',kind='Bill')=>put('rule',{name,type,kind,expected,category:cat(category),start:day(offset),frequency:'Monthly',priority:type==='Fixed'?'Essential':'Important',account:everyday,reminder:5});
  rule('Apartment rent','45000','Housing',2);rule('Internet plan','4500','Utilities',12,'Fixed','Subscription');
  rule('Electricity','7000','Utilities',17,'Variable');rule('Groceries','26000','Food & Groceries',8,'Variable','Commitment');
  rule('Phone plan','2200','Subscriptions',22,'Fixed','Subscription');
  put('planCreate',{month:m});put('planUpdate',{month:m,opening:'92600',salary:'185000',additional:'22000'});
  put('planItem',{month:m,name:'Car service',expected:'18000',type:'One-time',category:cat('Transportation'),due:day(20),priority:'Important',account:everyday});
  put('goal',{name:'Emergency fund',target:'300000',opening:'134000',due:addDays(bound[0],290),account:savings,color:colors[1],icon:'target',priority:'Essential',status:'Active'});
  put('goal',{name:'Weekend in Ella',target:'95000',opening:'37000',due:addDays(bound[0],140),color:colors[0],icon:'target',priority:'Optional',status:'Active'});
  put('planItem',{month:m,name:'Emergency fund allocation',expected:'15000',type:'Savings',goal:s.goals[0].id,due:day(24),priority:'Important'});
  const plannedId=n=>planFor(s,m).items.find(x=>x.name===n)?.id;
  const add=(name,type,amount,category,d,account=everyday,plan='')=>put('transaction',{name,type,amount,category:cat(category),date:d,account,plan});
  add('Monthly salary','Income','185000','Salary',day(0));
  add('Apartment rent','Expense','45000','Housing',day(2),everyday,plannedId('Apartment rent'));
  add('Market groceries','Expense','9350','Food & Groceries',day(4),everyday,plannedId('Groceries'));
  add('Train travel','Expense','1650','Transportation',day(5),cash);
  add('Freelance project','Income','22000','Freelance',day(6));
  add('Pharmacy','Expense','4250','Healthcare',day(7));
  for(let i=1;i<=5;i++){
    const a=monthBounds(shiftMonth(m,-i),s.settings.start)[0];
    add('Monthly salary','Income',String(180000+i*1000),'Salary',a);
    add('Housing and utilities','Expense',String(48000+i*2550),'Housing',addDays(a,3));
    add('Groceries and household','Expense',String(38600-i*1100),'Food & Groceries',addDays(a,9));
    add('Travel and errands','Expense',String(11800+i*3100),'Transportation',addDays(a,15));
  }
  put('budget',{month:m,category:cat('Food & Groceries'),limit:'24000',rollover:false});
  put('budget',{month:m,category:cat('Transportation'),limit:'12500',rollover:false});
  put('budget',{month:m,category:cat('Entertainment'),limit:'7500',rollover:false});
  put('loan',{name:'Car loan',type:'Vehicle loan',direction:'Owed by me',principal:'680000',interest:'12.5',next:day(24),installment:'22500',frequency:'Monthly'});
  put('scheduleLoan',{id:s.loans[0].id}); put('planGenerate',{month:m});
  s.demo=true;return s;
}
const options={colors,icons:iconNames};
