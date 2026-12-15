const safeItem = n=>Number.isSafeInteger(n)&&Math.abs(n)<=1e13;
const short = (s,n=2000)=>typeof s==='string'&&s.length<=n;
const one = (rows,k)=>rows.some(x=>x.id===k);
function validateWorkspace(s){
  const fail=()=>{throw Error('The backup format or a financial record is invalid. Restore a Ledger version 1 export.');};
  const chk=v=>{if(!v)fail();};
  const arr=(v,n)=>{chk(Array.isArray(v)&&v.length<=n);return v;};
  const records=(rows,n)=>{
    const list=arr(rows,n);const ids=new Set();
    for(const x of list){chk(x&&typeof x==='object'&&short(x.id,70)&&/^[\w-]+$/.test(x.id)&&!ids.has(x.id));ids.add(x.id);}
    return list;
  };
  chk(s?.version===1&&s.settings&&currencies.includes(s.settings.currency)&&typeof s.demo==='boolean');
  const sample=empty();
  apply(sample,'settings',s.settings);
  records(s.categories,500).forEach(x=>chk(short(x.name,100)&&['Income','Expense'].includes(x.type)&&(!x.parent||one(s.categories,x.parent))));
  records(s.accounts,250).forEach(x=>chk(short(x.name,100)&&currencies.includes(x.currency)&&safeItem(x.opening)&&safeItem(x.rate)&&x.rate>0));
  const tx=records(s.transactions,60000);
  let consolidated=0;
  const namesByMonth=new Set(), expenseIds=new Set(), incomeIds=new Set(), occurrences=new Set();
  const monthlyAmounts=new Map();
  arr(s.plans,240).forEach(p=>{
    chk(p&&validMonth(p.month));
    if(p.id===undefined&&p.name===undefined){
      p.id='plan-'+p.month;
      p.name='Monthly plan';
    }
  });
  records(s.plans,240).forEach(p=>{
    chk(short(p.name,100)&&p.name.trim()===p.name&&!!p.name&&['Draft','Finalized'].includes(p.status)&&[p.salary,p.opening,p.additional].every(safeItem));
    const name=p.month+':'+p.name.toLowerCase();
    chk(!namesByMonth.has(name));
    namesByMonth.add(name);
    let monthlyAmount=(monthlyAmounts.get(p.month)||0)+Math.abs(p.opening)+p.salary+p.additional;
    records(p.income===undefined?[]:p.income,1000).forEach(entry=>{
      chk(!incomeIds.has(entry.id)&&short(entry.name,100)&&!!entry.name&&safeItem(entry.amount)&&entry.amount>0&&(!entry.due||validDate(entry.due)));
      incomeIds.add(entry.id);
      monthlyAmount+=entry.amount;
    });
    records(p.items,1000).forEach(x=>{
      chk(!expenseIds.has(x.id)&&short(x.name,100)&&['Fixed','Variable','One-time','Savings'].includes(x.type)&&safeItem(x.expected)&&x.expected>=0&&(!x.due||validDate(x.due)));
      if(x.account)chk(one(s.accounts,x.account)); if(x.category)chk(one(s.categories,x.category));
      if(x.occurrence){
        const marker=p.month+':'+x.occurrence;
        chk(!occurrences.has(marker));
        occurrences.add(marker);
      }
      expenseIds.add(x.id);
      monthlyAmount+=x.expected;
    });arr(p.excluded,1000);
    chk(Number.isSafeInteger(monthlyAmount)&&monthlyAmount>=0);
    monthlyAmounts.set(p.month,monthlyAmount);
  });
  const occurring=new Set();
  tx.forEach(t=>{
    chk(short(t.name,100)&&validDate(t.date)&&['Income','Expense','Transfer','Refund','Adjustment','Repayment'].includes(t.type)&&one(s.accounts,t.account)
       &&(!t.to||one(s.accounts,t.to))&&t.currency===s.accounts.find(a=>a.id===t.account).currency&&[t.amount,t.received,t.rate,t.interest].every(safeItem)&&t.rate>0
       &&(!t.plan||expenseIds.has(t.plan))&&(!t.incomePlan||(t.type==='Income'&&!t.plan&&incomeIds.has(t.incomePlan)))&&(!t.category||one(s.categories,t.category))&&(!t.refundOf||tx.find(x=>x.id===t.refundOf)?.type==='Expense'));
    consolidated+=Math.abs(transactionBase(s,t));
    chk(Number.isSafeInteger(consolidated)&&consolidated<=8000000000000000);
    if(t.occurrence){chk(!occurring.has(t.occurrence));occurring.add(t.occurrence);}
    arr(t.tags,20).forEach(x=>chk(short(x,500)));
    arr(t.attachments,5).forEach(x=>chk(short(x.name,100)&&short(x.data,270000)&&/^[a-z0-9+/=]+$/i.test(x.data)));
  });
  records(s.rules,500).forEach(x=>{
    chk(short(x.name,100)&&validDate(x.start)&&(!x.end||validDate(x.end))&&safeItem(x.expected)&&x.expected>=0&&Number.isInteger(x.interval)&&x.interval>0
      &&['Daily','Weekly','Biweekly','Monthly','Quarterly','Yearly','Custom'].includes(x.frequency)&&(!x.account||one(s.accounts,x.account))
      &&(!x.auto||(x.expected>0&&validDate(x.autoFrom)&&['Income','Expense'].includes(x.postType)&&s.accounts.find(a=>a.id===x.account)?.currency===s.settings.currency)));
    arr(x.skips,5000).forEach(d=>chk(validDate(d)));
  });
  records(s.budgets,1000).forEach(x=>chk(validMonth(x.month)&&one(s.categories,x.category)&&safeItem(x.limit)&&x.limit>0));
  records(s.goals,250).forEach(x=>{
    chk(short(x.name,100)&&safeItem(x.target)&&x.target>0&&safeItem(x.opening)&&(!x.due||validDate(x.due)));
    records(x.contributions,5000).forEach(c=>chk(safeItem(c.amount)&&validDate(c.date)&&(!c.plan||expenseIds.has(c.plan))));
  });
  records(s.loans,250).forEach(x=>{
    chk(short(x.name,100)&&safeItem(x.principal)&&x.principal>0&&safeItem(x.interest)&&safeItem(x.installment));
    records(x.payments,5000).forEach(p=>chk(safeItem(p.principal)&&safeItem(p.interest)&&validDate(p.date)&&one(tx,p.transaction)));
  });
  if(s.savedTags!==undefined){
    const saved=arr(s.savedTags,60000);
    chk(new Set(saved).size===saved.length);
    saved.forEach(tag=>chk(short(tag,500)&&tag.trim()===tag&&!!tag&&!/[\r\n,]/.test(tag)));
  }
  arr(s.history,300);
  return s;
}

const fmt = (s,n,c=s.settings.currency) => money(n,c,s.settings.locale);
const rawFor = (s,n,c=s.settings.currency) => n===undefined?'':raw(n,c);
function currentMonth(s) { return financialMonth(dayFor(s),s.settings.start); }
const findCat = (s,n,t) => s.categories.find(c=>c.type===t&&c.name.toLowerCase()===n.toLowerCase());
const categoryLabel = (s,k) => get(s.categories,k)?.name||'Uncategorized';
const bankLabel = (s,k) => get(s.accounts,k)?.name||'No account';
const option = (value,label=value) => ({value:String(value),label:String(label)});
const choices = (names) => names.map(x=>option(x));
const categoryOption = (s, category, markArchived=false) => {
  const prefix=category.parent?categoryLabel(s,category.parent)+' / ':'';
  const suffix=markArchived&&category.archived?' (Archived)':'';
  return Object.assign(option(category.id,prefix+category.name+suffix),{categoryType:category.type});
};
const categoryOptions = (s,type='',keep='',blank='Uncategorized',includeArchived=false) => [option('',blank),
  ...s.categories.filter(c=>(includeArchived||!c.archived||c.id===keep)&&(!type||c.type===type)).map(c=>categoryOption(s,c,includeArchived))];
const accountOptions = (s,keep='',blank='No account') => [option('',blank),...s.accounts.filter(a=>!a.archived||a.id===keep).map(a=>Object.assign(option(a.id,a.name+' · '+a.currency),{currency:a.currency,rate:a.rate}))];
const planOptions = (s,goal='') => [option('','No link'),...s.plans.flatMap(p=>p.items.filter(x=>!x.cancelled&&(goal?x.goal===goal:x.type!=='Savings')).map(x=>option(x.id,p.month+' · '+p.name+' · '+x.name)))];
const categoryNameNative = s => String(s||'').trim().replace(/\s+/g,' ');
function migrateLegacy(old){
  must(old&&[1,2].includes(old.version)&&Array.isArray(old.entries),'The original Ledger file is invalid.');
  const s=empty();
  if(old.entries.length){
    s.accounts.push({id:id(),name:'Imported ledger',type:'Cash',currency:'LKR',opening:0,opened:'',rate:1000000,color:'#078567',icon:'wallet',archived:false,reconciled:''});
    const account=s.accounts[0].id;
    for(const e of old.entries){
      must(typeof e.id==='string'&&validDate(e.date)&&Number.isSafeInteger(e.cents)&&e.cents!==0,'The original Ledger contains an invalid transaction.');
      const type=e.cents>0?'Income':'Expense', name=categoryNameNative(e.category);
      const category=getOrCreateCategory(s,name,type);
      const row=saveTransaction(s,{id:e.id,name:e.description,type,date:e.date,amount:raw(Math.abs(e.cents)),account,category},true);
      row.description=e.description;
    }
  }
  for(const [month,limits] of Object.entries(old.budgets||{})){
    monthKey(month);
    for(const [name,limit] of Object.entries(limits)){
      must(Number.isSafeInteger(limit)&&limit>0,'The original Ledger contains an invalid budget.');
      s.budgets.push({id:id(),month,category:getOrCreateCategory(s,name,'Expense'),limit,rollover:false});
    }
  }
  return s;
}

function getOrCreateCategory(s,name,type){
  if(!name)return '';
  const existing=findCat(s,name,type);
  if(existing)return existing.id;
  apply(s,'category',{name,type,color:'#078567',icon:'tag'});
  return s.categories.at(-1).id;
}
function mutateWorkspace(old,action,data){
  const s=JSON.parse(JSON.stringify(old));
  if(action==='restore') return validateWorkspace(data.state);
  if(action==='pasteBackup') return validateWorkspace(JSON.parse(data.text));
  if(action==='pasteCsv'){importCsv(s,data.text);return s;}
  if(action==='postScheduled'){return postScheduled(s)?s:null;}
  if(action==='categoryMove'||action==='planMove')data.offset=Number(data.offset);
  if(action==='transaction'&&data.removeAttachments&&!data.attachments)data.attachments=[];
  apply(s,action,data);
  if(!['clearDemo','loadDemo'].includes(action)){
    s.history.unshift({id:id(),action,at:new Date().toISOString(),name:String(data.name||data.month||'').slice(0,100)});
    s.history=s.history.slice(0,300);
  }
  return s;
}
const row = (id,cells,actions=[]) => ({id,cells:cells.map(x=>String(x??'')),actions});
const action = (label,name,id='',value='') => ({label,name,id,value});
const group = (title,columns,rows,ops=[],note='') => ({title,columns,rows,ops,note});
const metric = (label,value,detail='',tone='') => ({label,value,detail,tone});
const transactionNames = ['Income','Expense','Transfer','Refund','Adjustment','Repayment'];
function planNumber(s, n) {
  const formatted=fmt(s,n).slice(s.settings.currency.length+1);
  const precision=units(s.settings.currency);
  return precision && n % (10 ** precision) === 0 ? formatted.slice(0, -(precision+1)) : formatted;
}
function planPresentation(s,p,summary) {
  const number=n=>planNumber(s,n);
  const linkedPaid=summary.items.filter(x=>!x.cancelled&&x.type!=='Savings').reduce((sum,x)=>sum+x.actual,0);
  const current=summary.updated+summary.commitments-summary.remainingIncome;
  return {
    paidProgress:summary.expected>0?Math.max(0,Math.min(1,linkedPaid/summary.expected)):0,
    income:number(expectedPlanIncome(p)), opening:number(p?.opening||0),
    available:number(summary.available), forecastFunds:number(summary.forecastFunds??summary.available), planned:number(summary.expected), paid:number(linkedPaid),
    due:number(summary.commitments), projected:number(summary.updated), original:number(summary.projected),
    unplanned:number(summary.unplanned), current:number(current), pendingIncome:number(summary.remainingIncome),
    negative:summary.updated<0
  };
}
function plannedIncomeTable(s,p,receipts){
  const entries=[];
  if(p){
    const edit=p.status==='Draft';
    for(const [key,label] of [['salary','Expected salary'],['additional','Additional expected income']]){
      if(p[key]>0)entries.push(row(p.id+'-'+key,[label,'—',fmt(s,p[key]),'—','—'],edit?[action('Edit plan','funds')]:[]));
    }
    for(const entry of p.income||[]){
      const remove=Object.assign(action('Delete','deletePlanIncome',entry.id,entry.name),{planId:p.id,month:p.month});
      const received=receipts.get(entry.id)||0;
      const actions=edit?[action('Edit','planIncome',entry.id),...(!received?[remove]:[])]:[];
      if(received)actions.push(action('Linked transactions','incomePayments',entry.id));
      entries.push(row(entry.id,[entry.name,entry.due||'—',fmt(s,entry.amount),fmt(s,received),fmt(s,Math.max(0,entry.amount-received))],actions));
    }
  }
  return group('Expected income',['Source','Expected date','Expected','Received','Remaining'],entries);
}
function plannedRows(s,p,m,result){
  if(!p)return [];
  const linked=linkedPlanItems(s);
  return expenseTypes.map(type=>{
    const found=result.items.filter(x=>x.type===type);
    const rows=found.map((x,i)=>{
      const history=type==='Variable'?expenseHistory(s,x,m):null;
      const note=[categoryLabel(s,x.category),x.priority,x.paymentDate?'Last paid '+x.paymentDate:'',history?'Previous '+fmt(s,history.previous)+' · Avg '+fmt(s,history.average):''].filter(Boolean).join(' · ');
      const ops=[];
      if(p.status==='Draft'){
        ops.push(action('Change amount','amount',x.id));
        if(i>0)ops.push(action('Earlier','moveItem',x.id,'-1'));
        if(i+1<found.length)ops.push(action('Later','moveItem',x.id,'1'));
      }
      if(!x.cancelled&&x.type!=='Savings')ops.push(action('Record payment','pay',x.id));
      if(!x.cancelled&&x.type==='Savings')ops.push(action('Record contribution','allocation',x.id));
      if(x.linked.length)ops.push(action('Linked payments','payments',x.id));
      return {
        id:x.id, planId:p.id, name:x.name, due:x.due, expected:planNumber(s,x.expected),
        actual:planNumber(s,x.actual), remaining:planNumber(s,x.remaining),
        category:categoryLabel(s,x.category),status:x.status, over:x.status==='Paid'&&x.variance>0?planNumber(s,x.variance):'',
        detail:note, actions:ops, inUse:linked.has(x.id), inline:p.status==='Draft'?rawFor(s,x.expected):''
      };
    });
    return {kind:type,total:planNumber(s,result.groups[type].expected),rows};
  });
}
function mobileCategoryIcon(label, fallback='tag') {
  const name=label.toLowerCase();
  if(/housing|rent|home/.test(name)) return 'home';
  if(/food|grocer|dining/.test(name)) return 'food';
  if(/health|medical/.test(name)) return 'heart';
  if(/transport|vehicle/.test(name)) return 'bus';
  if(/utilities/.test(name)) return 'bolt';
  return fallback;
}
function mobileTransaction(s,t) {
  const category=categoryLabel(s,t.category);
  const sign=['Income','Refund'].includes(t.type)?1:t.type==='Expense'?-1:0;
  const account=bankLabel(s,t.account)+(t.to?' → '+bankLabel(s,t.to):'');
  return {id:t.id,name:t.name,date:t.date,time:t.time,type:t.type,sign,
    subtitle:(t.category?category:t.type)+' · '+account,
    amount:(sign>0?'+':sign<0?'−':'')+(t.currency===s.settings.currency
      ?fmt(s,t.amount,t.currency).slice(t.currency.length+1):fmt(s,t.amount,t.currency)),
    icon:mobileCategoryIcon(category,t.type==='Transfer'?'transactions':t.type==='Income'?'wallet':'tag')};
}
function transactionGroup(s,rows,title='Transactions',ops=[]){
  return group(title,['Transaction','Date','Account','Category','Type','Amount','Planning'],rows.map(t=>row(t.id,
    [t.name+(t.tags.length?'\n'+t.tags.join(' · '):''),t.date+(t.time?' '+t.time:''),bankLabel(s,t.account)+(t.to?' → '+bankLabel(s,t.to):''),
    categoryLabel(s,t.category),t.type,fmt(s,t.amount,t.currency),t.plan||t.incomePlan||get(s.transactions,t.refundOf)?.plan?'Linked':['Expense','Refund'].includes(t.type)?'Unplanned':'—'],
    [action('Edit','transaction',t.id),...(['Income','Expense'].includes(t.type)?[action('Schedule','scheduleTx',t.id)]:[])])),ops);
}
function occurrenceGroups(s,bills){
  const filtered=s.rules.filter(r=>!bills||['Bill','Subscription'].includes(r.kind));
  const accepted=new Set(filtered.map(r=>r.id));
  const soon=upcoming(s,dayFor(s),60).filter(o=>accepted.has(o.rule.id));
  const history=s.transactions.filter(t=>s.plans.some(p=>p.items.some(x=>x.id===t.plan&&accepted.has(x.rule))));
  const rows=filtered.map(r=>{
    const yearly=Math.round(r.expected*({Daily:365,Weekly:52,Biweekly:26,Monthly:12,Quarterly:4,Yearly:1,Custom:365/r.interval}[r.frequency]));
    return row(r.id,[r.name+'\n'+categoryLabel(s,r.category),r.kind,r.frequency,fmt(s,r.expected),...(bills?[fmt(s,Math.round(yearly/12)),fmt(s,yearly)]:[]),
      soon.find(o=>o.rule.id===r.id)?.date||'—',r.trial||'—',r.cancelled?'Cancelled':r.paused?'Paused':r.end&&r.end<dayFor(s)?'Ended':'Active'],
      [action('Edit','rule',r.id),action('Payment history','rulePayments',r.id)]);
  });
  return [
    group(bills?'Bills and subscriptions':'Schedules',['Name','Kind','Frequency','Per payment',...(bills?['Monthly','Annual']:[]),'Next date','Trial ends','Status'],rows,[action('Add schedule','rule','',bills?'Bill':'Commitment')]),
    group('Upcoming occurrences',['Commitment','Date','Expected amount'],soon.slice(0,40).map(o=>row(o.rule.id,[o.rule.name,o.date,fmt(s,o.rule.expected)],[action('Skip occurrence','skip',o.rule.id,o.date)]))),
    transactionGroup(s,history,'Payment history')
  ];
}
function savingsProjection(s,g){
  const remaining=Math.max(0,g.target-saved(g)), today=dayFor(s);
  const due=g.due?Math.max(1,Number(g.due.slice(0,4))*12+Number(g.due.slice(5,7))-Number(today.slice(0,4))*12-Number(today.slice(5,7))+1):0;
  const start=shiftMonth(currentMonth(s),-2)+'-01';
  const average=g.contributions.filter(x=>x.date>=start&&x.date<=today).reduce((a,x)=>a+x.amount,0)/3;
  return [fmt(s,remaining),due?fmt(s,Math.ceil(remaining/due)):'—',remaining===0?'Completed':average>0?shiftMonth(currentMonth(s),Math.ceil(remaining/average)):'—'];
}
const reportKinds=['Cash flow','Spending by category','Spending trends','Fixed vs. variable','Planned vs. actual','Monthly comparison','Yearly comparison','Savings trends','Net worth','Account balances','Recurring commitments','Unplanned spending','Subscriptions','Loan repayments'];
function reportView(s,m,kind,from,to,category,account,includeMobile=true){
  const start=from||monthBounds(shiftMonth(m,-5),s.settings.start)[0];
  const end=to||addDays(monthBounds(m,s.settings.start)[1],-1);
  must(validDate(start)&&validDate(end)&&start<=end,'Choose a valid report date range.');
  const out=range(s,start,end,category,account);
  const months=[];
  for(let x=financialMonth(start,s.settings.start);x<=financialMonth(end,s.settings.start)&&months.length<120;x=shiftMonth(x,1)){
    const bounds=monthBounds(x,s.settings.start);
    months.push(Object.assign({month:x},range(s,bounds[0]>start?bounds[0]:start,addDays(bounds[1],-1)<end?addDays(bounds[1],-1):end,category,account)));
  }
  let result;
  if(kind==='Spending by category'){
    result=group(kind,['Category','Net spending'],Object.entries(out.groups).sort((a,b)=>b[1]-a[1]).map(([c,v])=>row(c,[categoryLabel(s,c),fmt(s,v)])));
  }else if(kind==='Unplanned spending'){
    result=transactionGroup(s,out.rows.filter(t=>actualAmount(s,t)&&!t.plan&&!get(s.transactions,t.refundOf)?.plan),kind);
  }else if(kind==='Loan repayments'){
    result=group(kind,['Loan','Original','Outstanding','Principal paid','Interest'],s.loans.map(l=>{
      const payments=l.payments.filter(p=>p.date>=start&&p.date<=end);
      return row(l.id,[l.name,fmt(s,l.principal),fmt(s,outstanding(l)),fmt(s,payments.reduce((a,p)=>a+p.principal,0)),fmt(s,payments.reduce((a,p)=>a+p.interest,0))]);
    }));
  }else if(kind==='Subscriptions'||kind==='Recurring commitments'){
    result=group(kind,['Name','Frequency','Expected','Confirmed payments'],s.rules.filter(r=>(kind!=='Subscriptions'||r.kind==='Subscription')&&(!category||r.category===category)&&(!account||r.account===account)).map(r=>{
      const ids=new Set(s.plans.flatMap(p=>p.items.filter(x=>x.rule===r.id).map(x=>x.id)));
      return row(r.id,[r.name,r.frequency,fmt(s,r.expected),fmt(s,out.rows.filter(t=>ids.has(t.plan)||ids.has(get(s.transactions,t.refundOf)?.plan)).reduce((a,t)=>a+actualAmount(s,t),0))]);
    }));
  }else if(kind==='Net worth'||kind==='Account balances'){
    const a=get(s.accounts,account);
    result=group(kind,a?['Month','Account balance']:['Month','Assets','Liabilities','Net worth'],months.map(x=>{
      const cutoff=[addDays(monthBounds(x.month,s.settings.start)[1],-1),end].sort()[0], w=worth(s,cutoff);
      return row(x.month,[x.month,...(a?[fmt(s,accountBalance(s,a,cutoff),a.currency)]:[fmt(s,w.assets),fmt(s,w.liabilities),fmt(s,w.net)])]);
    }));
  }else if(kind==='Fixed vs. variable'||kind==='Planned vs. actual'){
    result=group(kind,['Month','Fixed','Variable','One-time','Planned','Actual','Variance'],months.map(x=>{
      const items=plansFor(s,x.month).flatMap(p=>p.items).filter(i=>!i.cancelled&&i.type!=='Savings'&&(!category||i.category===category)&&(!account||i.account===account));
      const value=t=>items.filter(i=>i.type===t).reduce((a,i)=>a+i.expected,0), plan=items.reduce((a,i)=>a+i.expected,0);
      return row(x.month,[x.month,fmt(s,value('Fixed')),fmt(s,value('Variable')),fmt(s,value('One-time')),fmt(s,plan),fmt(s,x.expenses),fmt(s,x.expenses-plan)]);
    }));
  }else if(kind==='Savings trends'){
    result=group(kind,['Month','Net savings','Goal contributions'],months.map(x=>row(x.month,[x.month,fmt(s,x.net),fmt(s,s.goals.flatMap(g=>g.contributions).filter(c=>c.date>=start&&c.date<=end&&financialMonth(c.date,s.settings.start)===x.month).reduce((a,c)=>a+c.amount,0))])));
  }else if(kind==='Yearly comparison'){
    const years=Object.create(null);
    for(const m of months){const y=m.month.slice(0,4);const v=years[y]||[0,0,0];v[0]+=m.income;v[1]+=m.expenses;v[2]+=m.net;years[y]=v;}
    result=group(kind,['Year','Income','Expenses','Net savings'],Object.entries(years).map(([y,v])=>row(y,[y,...v.map(n=>fmt(s,n))])));
  }else{
    result=group(kind,['Month','Income','Expenses','Net savings','Unplanned'],months.map(x=>row(x.month,[x.month,fmt(s,x.income),fmt(s,x.expenses),fmt(s,x.net),fmt(s,x.unplanned)])));
  }
  let mobile;
  if(includeMobile){
    const scale=10**units(s.settings.currency);
    const rate=out.income>0?out.net/out.income:null;
    const categories=Object.entries(out.groups).filter(([,value])=>value!==0).sort((a,b)=>b[1]-a[1]);
    const total=categories.reduce((sum,[,value])=>sum+Math.max(0,value),0);
    mobile={
      firstMonth:months[0]?.month||start.slice(0,7),lastMonth:financialMonth(end,s.settings.start),
      count:months.length, income:fmt(s,out.income), expenses:fmt(s,out.expenses), net:fmt(s,out.net),
      rate, rateLabel:rate===null?'—':Math.round(rate*100)+'%',
      points:months.slice(-12).map(x=>({month:x.month,income:x.income/scale,expenses:x.expenses/scale,incomeText:fmt(s,x.income),expensesText:fmt(s,x.expenses)})),
      categories:categories.map(([id,value])=>{
        const name=categoryLabel(s,id);
        const share=total?value/total:0;
        return {name,amount:fmt(s,value),share,percent:total?Math.round(share*100)+'%':'—',icon:mobileCategoryIcon(name)};
      }),
      top:out.rows.filter(t=>actualAmount(s,t)>0).sort((a,b)=>actualAmount(s,b)-actualAmount(s,a)).slice(0,5).map(t=>{
        const entry=mobileTransaction(s,t);
        return Object.assign(entry,{subtitle:categoryLabel(s,t.category)+' · '+t.date,amount:'−'+fmt(s,actualAmount(s,t)).slice(s.settings.currency.length+1)});
      })
    };
  }
  return {group:result,mobile,metrics:[metric('Income',fmt(s,out.income)),metric('Expenses',fmt(s,out.expenses)),metric('Net savings',fmt(s,out.net)),metric('Unplanned spending',fmt(s,out.unplanned))],
    chart:months.slice(-12).map(x=>({label:x.month.slice(5),income:x.income,expenses:x.expenses,incomeText:fmt(s,x.income),expensesText:fmt(s,x.expenses)}))};
}
function mobileDonut(s, values) {
  const ordered = [...values].filter(([,amount])=>amount>0).sort((a,b)=>b[1]-a[1]);
  const total = ordered.reduce((sum,[,amount])=>sum+amount,0);
  const slices = ordered.length>4
    ? [...ordered.slice(0,3),[null,ordered.slice(3).reduce((sum,[,amount])=>sum+amount,0)]]
    : ordered;
  return {total:fmt(s,total),slices:slices.map(([category,amount])=>({
    label:category===null?'':categoryLabel(s,category),amount:fmt(s,amount),share:amount/total
  }))};
}
function plannedCategories(items) {
  const values = new Map();
  for(const item of items){
    if(!item.cancelled&&item.type!=='Savings')
      values.set(item.category,(values.get(item.category)||0)+item.expected);
  }
  return values;
}
function monthlyCategoryView(s,actual,monthly,plans,limits,receipts) {
  const expected = new Map(), received = new Map(), expenseCounts = new Map(), incomeCounts = new Map();
  const incomeCategories = new Map(s.categories.filter(c=>c.type==='Income').map(c=>[c.name.toLowerCase(),c.id]));
  const add = (values,key,amount) => values.set(key,(values.get(key)||0)+amount);
  for (const tx of actual.rows) {
    if(tx.type==='Income') {
      add(received,tx.category,transactionBase(s,tx));
      add(incomeCounts,tx.category,1);
    } else if(actualAmount(s,tx)) {
      add(expenseCounts,tx.category||'none',1);
    }
  }
  for(const plan of plans) {
    add(expected,incomeCategories.get('salary')||'',plan.salary);
    add(expected,'',plan.additional);
    for(const entry of plan.income||[])
      add(expected,incomeCategories.get(entry.name.trim().toLowerCase())||'',entry.amount);
  }
  const incomeTotal = [...expected.values()].reduce((sum,value)=>sum+value,0);
  const plannedIncome = plans.map(plan=>incomeProgress(plan,receipts));
  const receivedTotal = plannedIncome.reduce((sum,plan)=>sum+plan.received,0);
  const stillExpected = plannedIncome.reduce((sum,plan)=>sum+plan.remaining,0);
  const hasLimits = limits.size>0;
  const expenseTotal = (hasLimits ? [...limits.values()].reduce((sum,value)=>sum+value,0) : monthly.expected);
  const rows = (type, amount, targets, counts) => [
    ...s.categories.filter(c=>c.type===type&&!c.archived),
    ...(amount.get(type==='Expense'?'none':'')||targets.get('')?[{id:'',name:categoryLabel(s,'')}]:[])
  ].map(c=>{
    const key=c.id||(type==='Expense'?'none':'');
    const value=amount.get(key)||0, limit=targets.get(c.id)||0;
    return {id:c.id,name:c.name,icon:c.icon||'pie',color:categoryColors.includes(c.color)?c.color:'',amount:planNumber(s,value),
      limit:limit?planNumber(s,limit):'',count:counts.get(key)||0,ratio:limit>0?value/limit:0,sortAmount:value};
  }).sort((a,b)=>b.sortAmount-a.sortAmount);
  return {
    expenses:{donut:mobileDonut(s,Object.entries(actual.groups)),total:planNumber(s,expenseTotal),
      left:planNumber(s,expenseTotal-actual.expenses),hasLimits,
      rows:rows('Expense',new Map(Object.entries(actual.groups)),hasLimits?limits:plannedCategories(monthly.items),expenseCounts)},
    income:{donut:mobileDonut(s,expected),total:planNumber(s,incomeTotal),received:planNumber(s,receivedTotal),
      left:planNumber(s,stillExpected), rows:rows('Income',received,expected,incomeCounts)}
  };
}
function workspaceView(s,m,selected=''){
  const monthPlans=plansFor(s,m), p=planFor(s,m,selected)||monthPlans[0];
  const now=dayFor(s), actual=monthTotals(s,m), w=worth(s,now);
  const monthly=monthPlanMetrics(s,m,monthPlans,actual,now), single=monthPlans.length<2;
  const byId=new Map(monthly.items.map(item=>[item.id,item]));
  const receipts=linkedIncome(s);
  const individual=plan=>single?monthly:separatePlanMetrics(plan,monthly,byId,receipts);
  const summary=p?individual(p):monthly;
  const prev=p&&previousPlan(s,p);
  const cards=monthPlans.map(plan=>{
    const totals=individual(plan);
    return {id:plan.id,name:plan.name,status:plan.status,planned:fmt(s,totals.expected),balance:fmt(s,totals.updated),negative:totals.updated<0};
  });
  const latest=[...actual.rows].sort((a,b)=>(b.date+b.time).localeCompare(a.date+a.time));
  const balances=[metric('Available balance',fmt(s,w.available)),metric('Assets',fmt(s,w.assets)),metric('Liabilities',fmt(s,w.liabilities)),metric('Net worth',fmt(s,w.net))];
  const paymentIcons=new Map([['Utilities','bolt'],['Food & Groceries','bag'],['Housing','home']]);
  const upcomingGroup=items=>group('Upcoming payments',['Commitment','Due','Remaining','Status'],
    items.filter(x=>x.remaining>0&&x.due).sort((a,b)=>a.due.localeCompare(b.due)).slice(0,8).map(x=>Object.assign(
      row(x.id,[x.name,x.due,fmt(s,x.remaining),x.status],
      x.type==='Savings'?[action('Record contribution','allocation',x.id)]:[action('Record payment','pay',x.id)]),
      {icon:paymentIcons.get(categoryLabel(s,x.category))||'clock'})));
  const comparisons=[
    metric(single?'Actual expenses':'Payments in this plan',fmt(s,summary.actual)),metric('Unplanned expenses',fmt(s,summary.unplanned)),metric('Expense variance',fmt(s,summary.actual-summary.expected)),
    metric('Expected income outstanding',fmt(s,summary.remainingIncome)),metric('Updated projected balance',fmt(s,summary.updated)),
    metric('Planned savings',fmt(s,summary.allocations)),metric('Balance after savings',fmt(s,summary.afterSavings)),
    ...(prev?[metric('Previous month planned',fmt(s,planMetrics(s,prev).expected))]:[])];
  const budgetList=s.budgets.filter(x=>x.month===m);
  const budgetLimits=new Map();
  const budgetRows=budgetList.map(b=>{
    const x=budgetMetrics(s,b);
    budgetLimits.set(b.category,x.available);
    const r=row(b.id,[categoryLabel(s,b.category),fmt(s,b.limit),fmt(s,x.spent),fmt(s,x.remaining),fmt(s,x.carry),x.remaining<0?'Overspent':'On track'],[action('Edit','budget',b.id)]);
    r.progress=Math.max(0,Math.min(1,x.spent/x.available));return r;
  });
  const recent=upcomingGroup(monthly.items);
  const dashboardSummary={
    available:fmt(s,w.available),projected:fmt(s,monthly.projected),income:fmt(s,actual.income),expenses:fmt(s,actual.expenses),
    savings:fmt(s,actual.net),worth:fmt(s,w.net),anticipated:fmt(s,monthly.expected),unpaid:fmt(s,monthly.commitments)
  };
  const cashFlow=Array.from({length:6},(_,index)=>{
    const month=shiftMonth(m,index-5);
    const totals=index===5?actual:monthTotals(s,month);
    const scale=10**units(s.settings.currency);
    return {month,income:totals.income/scale,expenses:totals.expenses/scale,
      incomeText:fmt(s,totals.income),expensesText:fmt(s,totals.expenses)};
  });
  const dashboardCategories=mobileDonut(s,Object.entries(actual.groups));
  const planCategories=mobileDonut(s,plannedCategories(summary.items));
  const mobileCategories=monthlyCategoryView(s,actual,monthly,monthPlans,budgetLimits,receipts);
  const spendingRows=Object.entries(actual.groups).sort((a,b)=>b[1]-a[1]).slice(0,8).map(([c,v])=>{
    const r=row(c,[categoryLabel(s,c),fmt(s,v)]);
    r.progress=actual.expenses>0?Math.min(1,Math.max(0,v/actual.expenses)):0;
    return r;
  });
  const spending=group('Spending by category',['Category','Amount'],spendingRows);
  const goals=s.goals.map(g=>{
    const r=row(g.id,[g.name+'\n'+g.priority,fmt(s,saved(g)),fmt(s,g.target),...savingsProjection(s,g),g.status],[action('Edit','goal',g.id),action('Contribute / withdraw','contribution',g.id),action('History','goalHistory',g.id)]);
    r.progress=Math.max(0,Math.min(1,saved(g)/g.target));return r;
  });
  const goalGroup=group('Savings goals',['Goal','Saved','Target','Remaining','Monthly needed','Estimated completion','Status'],goals,[action('Add goal','goal')]);
  const activeAccounts=s.accounts.filter(a=>!a.archived);
  const dashboardAccounts=activeAccounts.slice(0,3).map(a=>{
    const balance=accountBalance(s,a,now);
    return {id:a.id,name:a.name,type:a.type,balance:fmt(s,balance,a.currency),negative:balance<0,
      icon:a.type==='Savings account'?'savings':a.type==='Cash'?'wallet':'bank'};
  });
  const accounts=group('Accounts and wallets',['Account','Type','Current balance','Opening balance','Reconciled','Status'],
    s.accounts.map(a=>Object.assign(row(a.id,[a.name+'\n'+a.currency,a.type,fmt(s,accountBalance(s,a),a.currency),fmt(s,a.opening,a.currency),a.reconciled||'—',a.archived?'Archived':'Active'],
    [action('History','accountHistory',a.id),action('Reconcile','reconcile',a.id),action('Adjust balance','adjust',a.id)]),{inUse:accountInUse(s,a.id)})),[action('Add account','account'),action('Transfer money','transaction','','Transfer')]);
  const debts=group('Loans and debts',['Name','Direction','Original principal','Outstanding','Interest rate','Next due','Status'],s.loans.map(l=>row(l.id,[l.name+'\n'+l.type,l.direction,fmt(s,l.principal),fmt(s,outstanding(l)),l.interest/100+'%',l.next||'—',outstanding(l)===0?'Paid':'Open'],
    [action('Edit','loan',l.id),action('Repayment history','loanHistory',l.id),...(l.account?[action('Record repayment','repay',l.id)]:[]),...(l.next&&l.installment&&l.direction==='Owed by me'?[action('Schedule in planning','scheduleLoan',l.id)]:[])])),[action('Add loan','loan')]);
  const usedCategories=referencedCategories(s);
  const category=group('Categories',['Name','Type','Parent','Status'],s.categories.map((c,index)=>{
    const order=[];
    if(index>0)order.push(action('Earlier','moveCategory',c.id,'-1'));
    if(index<s.categories.length-1)order.push(action('Later','moveCategory',c.id,'1'));
    const data=row(c.id,[c.name,c.type,c.parent?categoryLabel(s,c.parent):'—',c.archived?'Archived':'Active'],order);
    data.categoryStatus={archived:c.archived,inUse:usedCategories.has(c.id)};
    return data;
  }));
  const tagsList=tagNames(s).sort((a,b)=>a.localeCompare(b));
  const refundSources=new Set(s.transactions.map(t=>t.refundOf));
  const planLinks=linkedPlanItems(s);
  const sortedTransactions=[...s.transactions].sort((a,b)=>(b.date+b.time).localeCompare(a.date+a.time));
  const transactionTable=transactionGroup(s,sortedTransactions);
  for(const [index,record] of transactionTable.rows.entries()){
    record.mobile=mobileTransaction(s,sortedTransactions[index]);
    record.actions=record.actions.filter(op=>op.name!=='transaction');
    record.inUse=refundSources.has(record.id);
  }
  const notes=[];
  if(s.settings.reminders){
    const today=dayFor(s), cutoff=addDays(today,s.settings.lead);
    for(const plan of s.plans)for(const x of planMetrics(s,plan).items)if(x.due&&x.due<=cutoff&&x.remaining>0)notes.push(row(x.id,[x.name,x.due,x.status,fmt(s,x.remaining)]));
    const represented=new Set(s.plans.flatMap(p=>p.items.map(x=>x.occurrence)).concat(s.plans.flatMap(p=>p.excluded)));
    for(const x of upcoming(s,today,31))if(x.date<=addDays(today,x.rule.reminder||s.settings.lead)&&!represented.has(x.rule.id+':'+x.date))notes.push(row(x.rule.id,[x.rule.name,x.date,'Upcoming',fmt(s,x.rule.expected)]));
    for(const r of s.rules)if(!r.cancelled&&!r.paused&&r.trial&&r.trial>=today&&r.trial<=cutoff)notes.push(row(r.id,[r.name,r.trial,'Trial ends','—']));
    for(const b of s.budgets.filter(x=>x.month===currentMonth(s)))if(budgetMetrics(s,b).remaining<0)notes.push(row(b.id,[categoryLabel(s,b.category),b.month,'Overspent',fmt(s,-budgetMetrics(s,b).remaining)]));
  }
  return {
    monthLabel:native.monthLabel(m,s.settings.locale),today:dayFor(s),demo:s.demo,currency:s.settings.currency,name:s.settings.name,
    hasRecords:!!(s.accounts.length||s.transactions.length||s.plans.length||s.rules.length||s.goals.length||s.budgets.length||s.loans.length||s.savedTags?.length),
    hasAccounts:!!s.accounts.length,hasPlan:!!p,activePlanId:p?.id||'',planCards:cards,planStatus:p?.status||'', canEdit:p?.status==='Draft',planInUse:!!p&&(p.items.some(item=>planLinks.has(item.id))||(p.income||[]).some(entry=>receipts.has(entry.id))),
    dashboardSummary,dashboardUpcoming:recent,cashFlow,dashboardCategories,dashboardAccounts,planCategories,mobileCategories,
    dashboard:[metric('Available balance',dashboardSummary.available),metric('Monthly income',dashboardSummary.income,'Actual receipts','positive'),
      metric('Monthly expenses',dashboardSummary.expenses,'Net of refunds'),metric('Net savings',dashboardSummary.savings),
      metric('Net worth',dashboardSummary.worth),metric('Anticipated expenses',dashboardSummary.anticipated),metric('Unpaid commitments',dashboardSummary.unpaid),metric('Projected balance',dashboardSummary.projected)],
    dashboardGroups:[spending,recent,transactionGroup(s,latest.slice(0,6),'Recent transactions'),goalGroup],
    comparisons,planIncome:plannedIncomeTable(s,p,receipts),planGroups:plannedRows(s,p,m,summary),
    planPresentation:planPresentation(s,p,summary), planUpcoming:single?recent:upcomingGroup(summary.items),
    accounts:[accounts],balances,transactions:transactionTable,activeAccountCount:activeAccounts.length,
    transactionMonthBounds:monthBounds(m,s.settings.start),
    monthlyTransfers:fmt(s,actual.rows.filter(t=>t.type==='Transfer').reduce((sum,t)=>sum+transactionBase(s,t),0)),
    transactionFilters:s.transactions.map(t=>({id:t.id,category:t.category,account:t.account,to:t.to,type:t.type,date:t.date,converted:transactionBase(s,t),description:(t.description+' '+t.notes+' '+t.tags.join(' ')).toLowerCase(),plan:t.plan||t.incomePlan||get(s.transactions,t.refundOf)?.plan||''})),
    history:group('Transaction history',['Change','Record','Time'],s.history.filter(x=>/transaction|Csv|Scheduled/i.test(x.action)).slice(0,30).map(x=>row(x.id,[({transaction:'Saved transaction',deleteTransactions:'Deleted transactions',pasteCsv:'Imported CSV',postScheduled:'Posted scheduled transactions'})[x.action]||x.action,x.name||'—',x.at.slice(0,19).replace('T',' ')]))),
    recurring:occurrenceGroups(s,false),bills:occurrenceGroups(s,true),goals:[goalGroup],loans:[debts],categories:[category,group('Transaction tags',['Tag'],tagsList.map(t=>row(t,[t],[action('Find transactions','tagSearch','',t)])))],
    budgets:[group('Spending limits',['Category','Limit','Spent','Remaining','Rollover','Status'],budgetRows,[action('Add limit','budget')]),group('Budget history',['Month','Category','Limit','Spent','Remaining'],
      s.budgets.filter(b=>b.month!==m).sort((a,b)=>b.month.localeCompare(a.month)).slice(0,45).map(b=>row(b.id,[b.month,categoryLabel(s,b.category),fmt(s,b.limit),fmt(s,budgetMetrics(s,b).spent),fmt(s,budgetMetrics(s,b).remaining)],[action('Edit','budget',b.id)])))],
    notifications:group('Notifications',['Commitment','Date','Status','Amount'],notes.sort((a,b)=>a.cells[1].localeCompare(b.cells[1])).slice(0,40)),
    chart:reportView(s,m,'Cash flow','','','','',false).chart, reportKinds,
    categoryChoices:categoryOptions(s,"","","Uncategorized",true), accountChoices:accountOptions(s), appearance:s.settings.theme||"system",tagChoices:tagsList
  };
}
const line = (label,key,value='',type='text',opts=[],visibility='',required=false) => ({label,key,value:value??'',type,options:opts,visibility,required});
const pickField = (label,key,value,opts,visibility='') => line(label,key,value,'selection',opts,visibility);
const typedCategoryField = (label,key,value,options,scope) => Object.assign(
  pickField(label,key,value,options),{categoryScope:scope});
const checkField = (label,key,value,visibility='') => line(label,key,!!value,'check',[],visibility);
const amountField = (s,label,key,value,c=s.settings.currency,visibility='') => line(label,key,rawFor(s,value,c),'amount',[],visibility);
const hidden = (key,value) => line('',key,value,'hidden');
const dateField = (label,key,value,required=false) => line(label,key,value,'date',[],'',required);
const remove = (table,id) => id?{action:'delete',data:{table,id}}:null;
const colorsList=choices(options.colors), iconsList=choices(options.icons);
const editing = (title,action,fields,destructive=null,detail='',label='Save') => ({title,action,fields,destructive,detail,label});
function paymentDraft(s,item,paymentDate,fallbackAccount=''){
  if(!item||item.cancelled||item.type==='Savings')return null;
  const c=s.settings.currency;
  const loan=s.loans.find(l=>l.rule&&l.rule===item.rule&&l.account);
  const account=get(s.accounts,item.account)||get(s.accounts,fallbackAccount);
  const remaining=planMetrics(s,planFor(s,item.month,item.planId)).items.find(i=>i.id===item.id).remaining;
  return {name:item.name,type:loan?'Repayment':'Expense',plan:item.id,account:account?.id||'',category:item.category,
    date:paymentDate,to:loan?.account||'',loan:loan?.id||'',notes:item.notes||'',rate:account?.rate,
    amount:(!account||account.currency===c)&&remaining>0?remaining:undefined};
}
function transactionPlanFields(s,expenseId,incomeId){
  const visibility='type:Expense|Repayment|Income';
  const plans=[...s.plans].sort((a,b)=>b.month.localeCompare(a.month)||a.name.localeCompare(b.name));
  const choices=[option('','No link')], entries=[option('','')];
  let selected='';
  for(const plan of plans){
    const expenses=plan.items.filter(item=>item.type!=='Savings'&&(!item.cancelled||item.id===expenseId));
    const incomes=plan.income||[];
    if(!expenses.length&&!incomes.length)continue;
    choices.push(Object.assign(option(plan.id,native.monthLabel(plan.month,s.settings.locale)+' · '+plan.name),
      {expense:!!expenses.length,income:!!incomes.length}));
    for(const [kind,items,current] of [['expense',expenses,expenseId],['income',incomes,incomeId]]){
      for(const item of items){
        if(item.id===current)selected=plan.id;
        entries.push(Object.assign(option(item.id,item.due?item.name+' · '+item.due:item.name),{planId:plan.id,kind}));
      }
    }
  }
  if(choices.length===1)return [];
  return [Object.assign(pickField('Monthly plan','planGroup',selected,choices,visibility),{planSelector:'group',transient:true}),
    Object.assign(pickField('Planned expense','plan',incomeId||expenseId,entries,visibility),{planSelector:'entry',required:true})];
}
function repaymentChoices(s,keep){
  return [option('',''),...s.loans.filter(loan=>outstanding(loan)>0||loan.id===keep).map(loan=>{
    const remaining=outstanding(loan);
    const account=get(s.accounts,loan.account);
    return Object.assign(option(loan.id,loan.name+' · '+fmt(s,remaining)),{
      from:loan.direction==='Owed to me'&&!account?.archived?loan.account:'',
      to:loan.direction==='Owed by me'&&!account?.archived?loan.account:'',
      repaymentName:loan.name+' repayment',
      suggestedAmount:loan.installment&&remaining>0?rawFor(s,Math.min(loan.installment,remaining)):''
    });
  })];
}
function editor(s,m,kind,k,preset,selected=''){
  const c=s.settings.currency, today=dayFor(s), p=planFor(s,m,selected)||planFor(s,m);
  const pitem=()=>planned(s,k);
  let x;
  if(kind==='incomeDefaults'){
    const entry=plannedIncome(s,k);
    if(!entry)return {};
    const account=get(s.accounts,preset), remaining=Math.max(0,entry.amount-(linkedIncome(s).get(k)||0));
    return {defaults:{name:entry.name,date:entry.due||today,
      amount:(!account||account.currency===c)&&remaining>0?rawFor(s,remaining):'',
      rate:account?String(account.rate/1000000):'1'}};
  }
  if(kind==='paymentDefaults'){
    const item=pitem();
    const draft=paymentDraft(s,item,item?.due||today,preset);
    if(!draft)return {};
    draft.amount=rawFor(s,draft.amount);
    draft.rate=draft.rate===undefined?'1':String(draft.rate/1000000);
    return {defaults:draft,
      accounts:accountOptions(s,draft.account).filter(o=>o.value && [draft.account,draft.to].includes(o.value)),
      categories:categoryOptions(s,'Expense',draft.category).filter(o=>o.value&&o.value===draft.category)};
  }
  if(kind==='transaction'||['pay','repay','adjust'].includes(kind)){
    if(!s.accounts.length)return {redirect:'account',detail:'Add an account before recording transactions.'};
    const stored=kind==='transaction'?get(s.transactions,k):null;
    x=stored||{type:preset||'Expense',date:today};
    if(kind==='adjust')x={type:'Adjustment',date:today,account:k,name:'Balance adjustment'};
    if(kind==='pay'){
      x=paymentDraft(s,pitem(),today);
      if(!x)return {};
    }
    if(kind==='repay'){
      const l=get(s.loans,k);if(!l?.account)return {};
      x={name:l.name+' repayment',type:'Repayment',loan:k,date:today,amount:l.installment||undefined,
         account:l.direction==='Owed to me'?l.account:'',to:l.direction==='Owed by me'?l.account:''};
    }
    const currency=get(s.accounts,x.account)?.currency||c,toCurrency=get(s.accounts,x.to)?.currency||c;
    return editing(stored?'Edit transaction':'Add transaction','transaction',[
      hidden('id',stored?.id),hidden('occurrence',x.occurrence),hidden('originalAttachments',stored?.attachments||[]),
      line('Name','name',x.name,'text',[],'',true),pickField('Type','type',x.type,choices(types)),
      Object.assign(pickField('Loan or debt','loan',x.loan,repaymentChoices(s,x.loan),'type:Repayment'),{required:true}),
      ...transactionPlanFields(s,x.plan,x.incomePlan),
      pickField('Account','account',x.account,accountOptions(s,x.account,'Choose an account')),amountField(s,'Amount','amount',x.amount,currency),
      pickField('Receiving account','to',x.to,accountOptions(s,x.to,'Choose an account'),'type:Transfer|Repayment'),
      Object.assign(amountField(s,'Receiving amount','received',x.received,toCurrency,'type:Transfer'),{currencyScope:'destination'}),
      amountField(s,'Interest portion','interest',x.interest,currency,'type:Repayment'),
      Object.assign(line('Recorded exchange rate to '+c,'rate',x.rate===undefined?'1':String(x.rate/1000000),'amount'),{currencyScope:'source'}),
      dateField('Date','date',x.date,true),
      typedCategoryField('Category','category',x.category,categoryOptions(s,'',x.category),'transaction'),
      pickField('Original expense','refundOf',x.refundOf,[option('','No link'),...s.transactions.filter(t=>t.type==='Expense'&&t.id!==k).map(t=>option(t.id,t.name+' · '+t.date))],'type:Refund'),
      ...[line('Time (HH:MM)','time',x.time),line('Tags (comma-separated)','tags',x.tags?.join(', ')),
        line('Description','description',x.description),line('Notes','notes',x.notes,'notes'),
        ...(x.attachments?.length?[checkField('Remove existing attachments','removeAttachments',false)]:[])
      ].map(field=>Object.assign(field,{advanced:true}))
    ],stored?{action:'deleteTransactions',data:{ids:[k]}}:null);

  }
  if(kind==='account'){
    x=get(s.accounts,k)||{type:'Bank account',currency:c,opening:0,color:options.colors[0],icon:'bank'};
    return editing(k?'Edit account':'Add account','account',[hidden('id',k),line('Name','name',x.name,'text',[],'',true),
     pickField('Type','type',x.type,choices(accountTypes)),pickField('Currency','currency',x.currency,choices(currencies)),
     amountField(s,'Opening balance in account currency','opening',x.opening,x.currency),dateField('Opening date','opened',x.opened),
     line('Recorded exchange rate to '+c,'rate',x.rate===undefined?'1':String(x.rate/1000000),'amount'),
     pickField('Color','color',x.color,colorsList),pickField('Icon','icon',x.icon,iconsList),checkField('Archive account','archived',x.archived)],k&&accountInUse(s,k)?null:remove('accounts',k));
  }
  if(kind==='reconcile'){
    x=get(s.accounts,k);if(!x)return {};
    return editing('Reconcile '+x.name,'reconcile',[hidden('id',k),dateField('Statement date','date',today,true),
      amountField(s,'Statement balance','balance',accountBalance(s,x,today),x.currency)],null,'If the balance differs, review transactions or record a balance adjustment.','Reconcile');
  }
  if(kind==='newPlan'){
    const selected=preset?monthKey(preset):m;
    const previous=plansFor(s,shiftMonth(selected,-1));
    return editing('Create monthly plan','planCreate',[hidden('month',selected),line('Plan name','name',defaultPlanName(s,selected),'text',[],'',true),
      ...(previous.length?[pickField('Copy from previous month','copyFrom','',[option('','Start fresh'),...previous.map(plan=>option(plan.id,plan.name))])]:[])],
      null,'','Create');
  }
  if(kind==='funds'){
    if(!p||p.status!=='Draft')return {};
    return editing('Edit plan','planUpdate',[hidden('month',m),hidden('planId',p.id),line('Plan name','name',p.name,'text',[],'',true),
      amountField(s,'Opening available balance','opening',p.opening),amountField(s,'Expected salary','salary',p.salary),
      amountField(s,'Additional expected income','additional',p.additional)]);
  }
  if(kind==='planIncome'){
    if(!p||p.status!=='Draft')return {};
    const entry=k?get(p.income||[],k):{};
    if(!entry)return {};
    const keys=[hidden('month',p.month),hidden('planId',p.id),hidden('id',k)];
    const removal=k&&!linkedIncome(s).has(k)?{action:'deletePlanIncome',data:{month:p.month,planId:p.id,id:k}}:null;
    return editing(k?'Edit income':'Add income','planIncome',[...keys,
      line('Income source','name',entry.name,'text',[],'',true),
      amountField(s,'Expected amount','amount',entry.amount),
      dateField('Expected date','due',entry.due)],removal);
  }
  if(kind==='item'||kind==='amount'){
    const owner=k?get(s.plans,pitem()?.planId):p;
    if(!owner||owner.status!=='Draft')return {};
    x= k?get(owner.items,k):{type:preset||'Fixed',priority:'Essential'};
    if(!x)return {};
    const keys=[hidden('month',owner.month),hidden('planId',owner.id),hidden('id',k)];
    if(kind==='amount')return editing('Change expected amount','planInline',[...keys,amountField(s,'Expected amount','expected',x.expected)]);
    const h=x.type==='Variable'?expenseHistory(s,x,owner.month):null;
    const targets=s.plans.filter(plan=>plan.id!==owner.id&&plan.status==='Draft');
    return editing(k?'Edit commitment':'Add commitment','planItem',[...keys,
      line('Expense name','name',x.name,'text',[],'',true),pickField('Expense type','type',x.type,choices(expenseTypes)),
      amountField(s,'Expected amount','expected',x.expected??h?.suggested),pickField('Category','category',x.category,categoryOptions(s,'Expense',x.category)),
      dateField('Expected payment date','due',x.due),pickField('Payment account','account',x.account,accountOptions(s,x.account)),
      pickField('Priority','priority',x.priority,choices(priorities)),pickField('Savings goal','goal',x.goal,[option('','Choose a goal'),...s.goals.map(g=>option(g.id,g.name))],'type:Savings'),
      line('Reschedule to month (YYYY-MM)','target','','month',[],'type:One-time'),
      ...(targets.length?[pickField('Move to saved plan','targetPlanId','',[option('','No destination plan selected'),...targets.map(plan=>option(plan.id,plan.month+' · '+plan.name))],'type:One-time')]:[]),
      checkField('Cancel this commitment','cancelled',x.cancelled),line('Notes','notes',x.notes,'notes')],
      k&&!linkedPlanItems(s).has(k)?{action:'deletePlanItem',data:{month:owner.month,planId:owner.id,id:k}}:null,h?'Previous month '+fmt(s,h.previous)+' · Historical average '+fmt(s,h.average)+' · Suggested '+fmt(s,h.suggested):'');
  }
  if(kind==='rule'||kind==='scheduleTx'){
    const tx=get(s.transactions,k);
    if(kind==='scheduleTx'&&(!tx||!['Income','Expense'].includes(tx.type)))return {};
    x=kind==='scheduleTx'?{kind:'Transaction',name:tx.name,expected:transactionBase(s,tx),account:tx.account,category:tx.category,postType:tx.type}
      :get(s.rules,k)||{kind:preset||'Commitment'};
    const ruleId=kind==='scheduleTx'?'':k;
    return editing(ruleId?'Edit schedule':'Add schedule','rule',[hidden('id',ruleId),line('Name','name',x.name,'text',[],'',true),pickField('Kind','kind',x.kind,choices(['Commitment','Bill','Subscription','Transaction','Loan'])),
      pickField('Expense type','type',x.type||'Fixed',choices(['Fixed','Variable'])),amountField(s,'Expected amount','expected',x.expected),
      pickField('Frequency','frequency',x.frequency||'Monthly',choices(frequencies)),line('Repeat every N days','interval',x.interval||1,'number',[],'frequency:Custom'),
      dateField('First due date','start',x.start||today,true),dateField('End date','end',x.end),pickField('Payment account','account',x.account,accountOptions(s,x.account)),
      typedCategoryField('Category','category',x.category,categoryOptions(s,'',x.category),'schedule'),pickField('Priority','priority',x.priority||'Essential',choices(priorities)),
      line('Remind days ahead','reminder',x.reminder??7,'number'),line('Trial expiration (YYYY-MM-DD)','trial',x.trial,'date',[],'kind:Subscription'),
      pickField('Transaction type','postType',x.postType||'Expense',choices(['Expense','Income']),'kind:Transaction'),
      checkField('Post scheduled transactions when Ledger opens','auto',x.auto,'kind:Transaction'),checkField('Pause schedule','paused',x.paused),
      checkField('Cancel subscription','cancelled',x.cancelled,'kind:Subscription'),line('Notes','notes',x.notes,'notes')],remove('rules',ruleId),
      'Generated commitments are separate from posted transactions. Edits apply to future generation.');
  }
  if(kind==='budget'){
    x=get(s.budgets,k)||{month:m};
    return editing(k?'Edit spending limit':'Add spending limit','budget',[hidden('id',k),line('Financial month (YYYY-MM)','month',x.month,'month'),
      pickField('Expense category','category',x.category,categoryOptions(s,'Expense',x.category,'Choose a category')),
      amountField(s,'Spending limit','limit',x.limit),checkField('Carry forward unused budget','rollover',x.rollover)],remove('budgets',k));
  }
  if(kind==='goal'){
    x=get(s.goals,k)||{opening:0,color:options.colors[1],icon:'target',priority:'Important',status:'Active'};
    return editing(k?'Edit savings goal':'Add savings goal','goal',[hidden('id',k),line('Goal name','name',x.name,'text',[],'',true),
      amountField(s,'Target amount','target',x.target),amountField(s,'Starting savings','opening',x.opening),dateField('Target date','due',x.due),
      pickField('Linked savings account','account',x.account,accountOptions(s,x.account)),pickField('Priority','priority',x.priority,choices(priorities)),
      pickField('Status','status',x.status,choices(['Active','Completed','Archived'])),pickField('Color','color',x.color,colorsList),
      pickField('Icon','icon',x.icon,iconsList),line('Notes','notes',x.notes,'notes')],remove('goals',k));
  }
  if(kind==='contribution'||kind==='allocation'){
    const x=kind==='allocation'?pitem():null, goal=get(s.goals,x?.goal||k);if(!goal)return {};
    return editing('Update '+goal.name,'contribute',[hidden('id',goal.id),pickField('Direction','kind','add',[option('add','Contribution'),option('withdraw','Withdrawal')]),
      amountField(s,'Amount','amount',undefined),dateField('Date','date',today,true),pickField('Monthly savings allocation','plan',x?.id,planOptions(s,goal.id)),line('Notes','notes','','notes')],null,
      'Contributions record progress. Record a transfer separately if money moved between accounts.');
  }
  if(kind==='loan'){
    x=get(s.loans,k)||{type:'Personal loan',direction:'Owed by me',frequency:'Monthly'};
    return editing(k?'Edit loan or debt':'Add loan or debt','loan',[hidden('id',k),line('Name','name',x.name,'text',[],'',true),
      pickField('Loan type','type',x.type,choices(['Personal loan','Vehicle loan','Home loan','Credit card debt','Money borrowed','Money lent','Installments'])),
      pickField('Direction','direction',x.direction,choices(['Owed by me','Owed to me'])),amountField(s,'Original principal','principal',x.principal),
      line('Annual interest rate (%)','interest',String((x.interest||0)/100),'amount'),dateField('Next repayment','next',x.next),
      amountField(s,'Scheduled repayment','installment',x.installment),pickField('Frequency','frequency',x.frequency,choices(frequencies)),
      pickField('Liability or receivable account','account',x.account,accountOptions(s,x.account)),line('Notes','notes',x.notes,'notes')],remove('loans',k));
  }
  if(kind==='tag'){
    if(k&&!tagNames(s).includes(k))return {};
    return editing(k?'Edit tag':'Add tag','tag',[hidden('previous',k),line('Name','name',k,'text',[],'',true)],
      k?{action:'deleteTag',data:{name:k}}:null);
  }
  if(kind==='category'){
    x=get(s.categories,k)||{type:preset==='Income'?'Income':'Expense',color:options.colors[0],icon:'tag'};
    const inUse=!!k&&referencedCategories(s).has(k);
    return editing(k?'Edit category':'Add category','category',[hidden('id',k),line('Name','name',x.name,'text',[],'',true),
      pickField('Type','type',x.type,choices(['Expense','Income'])),typedCategoryField('Parent category','parent',x.parent,
      [option('','No parent'),...s.categories.filter(c=>!c.parent&&(!c.archived||c.id===x.parent)&&c.id!==k).map(c=>categoryOption(s,c))],'parent'),
      pickField('Icon','icon',x.icon,iconsList),pickField('Color','color',x.color,colorsList.concat(choices(categoryColors))),checkField('Archive category','archived',x.archived)],
      inUse?null:remove('categories',k), inUse?'This category is linked to other records. Archive it to keep its history.':'');
  }
  if(kind==='settings'){
    x=s.settings;
    return editing('Local preferences','settings',[line('Display name','name',x.name),pickField('Base currency','currency',c,choices(currencies)),
      pickField('Appearance','theme',x.theme||'system',[option('system','Follow Omarchy'),option('light','Light'),option('dark','Dark')]),
      line('Number and date locale','locale',x.locale),line('Time zone','timezone',x.timezone),line('First day of each financial month (1–28)','start',x.start,'number'),
      checkField('Show payment and overspending alerts','reminders',x.reminders),line('Reminder lead time (days)','lead',x.lead,'number')],null,
      'Set a base currency before entering financial records.');
  }
  if(kind==='goalHistory'){
    const g=get(s.goals,k);
    return {title:g?.name||'Savings goal',group:group('Contribution history',['Date','Amount','Notes'],(g?.contributions||[]).map(x=>row(x.id,[x.date,fmt(s,x.amount),x.notes])))};
  }
  if(kind==='loanHistory'){
    const l=get(s.loans,k);
    return {title:l?.name||'Loan',group:group('Repayment history',['Date','Principal','Interest'],(l?.payments||[]).map(x=>row(x.id,[x.date,fmt(s,x.principal),fmt(s,x.interest)],[action('Edit transaction','transaction',x.transaction)])))};
  }
  if(kind==='notifications')return {title:'Notifications',group:workspaceView(s,m).notifications};
  if(kind==='incomePayments'){
    return {title:'Linked income transactions',group:transactionGroup(s,s.transactions.filter(t=>t.incomePlan===k))};
  }
  if(kind==='payments'||kind==='rulePayments'){
    const ids=kind==='payments'?[k]:s.plans.flatMap(p=>p.items.filter(x=>x.rule===k).map(x=>x.id));
    return {title:'Payment history',group:transactionGroup(s,s.transactions.filter(t=>ids.includes(t.plan)||ids.includes(get(s.transactions,t.refundOf)?.plan)))};
  }
  return {};
}

function legacySummary(s){
  const all=range(s,'0001-01-01','9999-12-31');
  return {currency:s.settings.currency,incomeCents:all.income,expenseCents:all.expenses,balanceCents:all.net,
    entries:s.transactions.slice().reverse().filter(t=>t.type==='Income'||t.type==='Expense').sort((a,b)=>b.date.localeCompare(a.date)).map(t=>({id:t.id,date:t.date,description:t.name,
      cents:(t.type==='Expense'?-1:1)*transactionBase(s,t),category:t.category?categoryLabel(s,t.category):''}))};
}
function legacyBudget(s,m){
  monthKey(m);
  const actual=monthTotals(s,m), budget=new Map(s.budgets.filter(b=>b.month===m).map(b=>[b.category,b.limit]));
  const keys=[...new Set([...budget.keys(),...Object.keys(actual.groups)])];
  const planned=Array.from(budget.values()).reduce((a,n)=>a+n,0);
  return {month:m,plannedCents:planned,spentCents:actual.expenses,incomeCents:actual.income,remainingCents:planned-actual.expenses,
    categories:keys.map(k=>({category:k==='none'?'':categoryLabel(s,k),plannedCents:budget.get(k)||0,spentCents:actual.groups[k]||0,remainingCents:(budget.get(k)||0)-(actual.groups[k]||0)}))};
}
function legacyMutation(old,op,args){
  const s=JSON.parse(JSON.stringify(old)), [a,b,c,d,e,g]=args;
  if(op==='remove'){deleteTransaction(s,a);return s;}
  if(op==='budget'){
    const category=getOrCreateCategory(s,b,'Expense');
    const existing=s.budgets.find(x=>x.month===a&&x.category===category);
    if(amount(c,s.settings.currency)===0){if(existing)removeRecord(s,'budgets',existing.id);}
    else apply(s,'budget',{month:a,category,limit:c,id:existing?.id,rollover:!!existing?.rollover});
    return s;
  }
  const edit=op==='edit', current=edit?get(s.transactions,a):null;
  if(edit)must(current,'This transaction no longer exists.');
  const kind=(edit?b:a)==='income'?'Income':'Expense';
  let account=current?.account||s.accounts.find(x=>!x.archived&&x.currency===s.settings.currency)?.id;
  if(!account){
    apply(s,'account',{name:'Cash',type:'Cash',currency:s.settings.currency,opening:'0',color:options.colors[1],icon:'cash'});
    account=s.accounts.at(-1).id;
  }
  const category=(edit?g:e)===undefined?current?.category:getOrCreateCategory(s,edit?g:e,kind);
  saveTransaction(s,Object.assign({},current,{id:current?.id,type:kind,amount:edit?c:b,date:edit?d:c,name:edit?e:d,account,category,
    received:current?.received,rate:current?.rate?current.rate/1000000:'1',tags:current?.tags?.join(', '),interest:current?.interest?raw(current.interest,current.currency):'0'}));
  return s;
}

function csvFormat(columns,rows){
  const esc=v=>{
    const x=String(v??'');
    const safe=/^[\t\r\n]*[=+@]/.test(x)||/^-[^0-9]/.test(x)?"'"+x:x;
    return '"'+safe.replace(/"/g,'""')+'"';
  };
  return [columns,...rows].map(x=>x.map(esc).join(',')).join('\r\n')+'\r\n';
}
const csvColumns=['id','name','type','date','time','amount','currency','account','destination','received','rate','category','subcategory','description','notes','tags','plannedId','refundOf','interest','loan','plannedIncomeId'];
function exportText(s,m,kind,options){
  if(kind==='backup')return JSON.stringify(s,null,2);
  if(kind==='report'){const r=reportView(s,m,options.kind,options.from,options.to,options.category,options.account,false).group;return csvFormat(r.columns,r.rows.map(x=>x.cells));}
  if(kind==='attachment'){
    const record=get(s.transactions,options.id);const a=record?.attachments[Number(options.index)];
    must(a,'Attachment not found.');return a.data;
  }
  const rows=s.transactions.map(t=>{
    const category=get(s.categories,t.category), destination=get(s.accounts,t.to);
    return [t.id,t.name,t.type,t.date,t.time,raw(t.amount,t.currency),t.currency,bankLabel(s,t.account),destination?.name||'',destination?raw(t.received,destination.currency):'',t.rate/1000000,
      category?.parent?categoryLabel(s,category.parent):category?.name||'',category?.parent?category.name:'',t.description,t.notes,t.tags.join(', '),t.plan,t.refundOf,
      t.interest?raw(t.interest,t.currency):'',t.loan,t.incomePlan||''];
  });
  return csvFormat(csvColumns,rows);
}
function importCsv(s,text){
  const input=String(text||'').replace(/^\ufeff/,'');
  let result=[],row=[],value='',quoted=false;
  for(let i=0;i<input.length;i++){
    const c=input[i];
    if(quoted){if(c==='"'){if(input[i+1]==='"'){value+='"';i++;}else quoted=false;}else value+=c;}
    else if(c==='"'&&!value)quoted=true;
    else if(c===','){row.push(value);value='';}
    else if(c==='\n'||c==='\r'){
      if(c==='\r'&&input[i+1]==='\n')i++;
      row.push(value);if(row.some(Boolean))result.push(row);row=[];value='';
    }else value+=c;
  }
  must(!quoted,'The CSV contains an unclosed quoted field.');
  row.push(value);if(row.some(Boolean))result.push(row);
  must(result.length>=2,'The CSV needs a header and at least one transaction.');
  const keys=result.shift().map(x=>x.trim().toLowerCase());
  const rows=result.map((x,i)=>{
    must(x.length===keys.length,'CSV row '+(i+2)+' contains the wrong number of columns.');
    const r=Object.fromEntries(keys.map((k,j)=>[k,x[j]]));
    const a=s.accounts.find(a=>a.name===r.account), b=s.accounts.find(a=>a.name===r.destination);
    must(a&&(!r.currency||r.currency===a.currency),'Create the account '+r.account+' in its recorded currency before importing.');
    const type=r.type==='Income'?'Income':'Expense', cat=findCat(s,r.subcategory||r.category||'',type);
    must(!(r.category||r.subcategory)||cat,'Create the category '+(r.subcategory||r.category)+' before importing.');
    return {id:r.id,name:r.name,type:r.type,date:r.date,time:r.time,amount:r.amount,account:a.id,to:b?.id,received:r.received,rate:r.rate||a.rate/1000000,
      category:cat?.id,description:r.description,notes:r.notes,tags:r.tags,plan:r.plannedid,incomePlan:r.plannedincomeid,refundOf:r.refundof,interest:r.interest,loan:r.loan};
  });
  apply(s,'importTransactions',{rows});
}

function loadWorkspaceJson(text,legacy) {
  const records=JSON.parse(text);
  return legacy?migrateLegacy(records):validateWorkspace(records);
}

function mutateFromJson(s,action,text) { return mutateWorkspace(s,action,JSON.parse(text)); }


function forecastFunds(s,m,json) {
  const values=JSON.parse(json), stored=planFor(s,values.month||m,values.planId||'');
  if(!stored)return [];
  const planned=Object.assign({},stored,{
    opening:amount(values.opening,s.settings.currency,true),salary:amount(values.salary,s.settings.currency),
    additional:amount(values.additional,s.settings.currency)
  });
  const forecast=planMetrics(s,planned);
  return [metric('Available funds',fmt(s,forecast.available)),
          metric('Projected balance',fmt(s,forecast.projected)),
          metric('Balance after savings',fmt(s,forecast.afterSavings)),
          metric('Unpaid commitments',fmt(s,forecast.commitments))];
}
