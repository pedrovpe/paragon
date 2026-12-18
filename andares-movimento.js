/* ANDARES — alcance por percurso ortogonal, sem cruzar obstáculos ou tokens. */
(function(root){
 function reachable(start, movement, blocked=[]){
  const result=new Set();
  if(!Number.isInteger(start)||start<0||start>80||!Number.isInteger(movement)||movement<1)return result;
  const obstacles=new Set(blocked),visited=new Set([start]),queue=[[start,0]];
  for(let head=0;head<queue.length;head++){
   const [i,d]=queue[head];
   if(d>=movement)continue;
   const neighbors=[];
   if(i%9>0)neighbors.push(i-1);
   if(i%9<8)neighbors.push(i+1);
   if(i>=9)neighbors.push(i-9);
   if(i<72)neighbors.push(i+9);
   for(const n of neighbors){
    if(obstacles.has(n)||visited.has(n))continue;
    visited.add(n);result.add(n);queue.push([n,d+1]);
   }
  }
  return result;
 }
 root.AndaresMovement=Object.freeze({reachable});
})(typeof window==='undefined'?globalThis:window);
