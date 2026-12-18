/* ANDARES — alcance e caminho ortogonal, sem cruzar obstáculos ou tokens. */
(function(root){
 function search(start,movement,blocked=[]){
  const parents=new Map();
  if(!Number.isInteger(start)||start<0||start>80||!Number.isInteger(movement)||movement<1)return parents;
  const obstacles=new Set(blocked),queue=[[start,0]];
  parents.set(start,null);
  for(let head=0;head<queue.length;head++){
   const [i,d]=queue[head];
   if(d>=movement)continue;
   const neighbors=[];
   if(i%9>0)neighbors.push(i-1);
   if(i%9<8)neighbors.push(i+1);
   if(i>=9)neighbors.push(i-9);
   if(i<72)neighbors.push(i+9);
   for(const n of neighbors){
    if(obstacles.has(n)||parents.has(n))continue;
    parents.set(n,i);queue.push([n,d+1]);
   }
  }
  return parents;
 }
 function reachable(start,movement,blocked=[]){
  const cells=new Set(search(start,movement,blocked).keys());
  cells.delete(start);return cells;
 }
 function path(start,destination,movement,blocked=[]){
  if(start===destination||!Number.isInteger(destination)||destination<0||destination>80)return [];
  const parents=search(start,movement,blocked);
  if(!parents.has(destination))return [];
  const route=[];
  for(let i=destination;i!==null;i=parents.get(i))route.push(i);
  return route.reverse();
 }
 root.AndaresMovement=Object.freeze({reachable,path});
})(typeof window==='undefined'?globalThis:window);
