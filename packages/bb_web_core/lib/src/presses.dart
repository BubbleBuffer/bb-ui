/// Kept by the page until its script is there: what was pressed or set in an
/// island, or anywhere on a page without islands. Called for each as it is
/// taken over.
const keptPresses = '''
var bbGive=(()=>{
const kinds=['click','input','change','keydown'],kept=[],touched=new Set();
const near=t=>document.querySelector('[data-island]')?t.closest&&t.closest('[data-island]'):document.getElementById('app');
const keep=e=>{
const own=near(e.target);
if(!own||own.hasAttribute('data-taken'))return;
if(e.type==='keydown'){
if(e.key!=='Enter'||e.shiftKey||e.isComposing||!e.target.matches('input,textarea[data-submit]'))return;
e.preventDefault()}
touched.add(own);
kept.push([e.type,e.target,e.target.value,own])};
for(const k of kinds)addEventListener(k,keep,true);
const give=root=>{
root.setAttribute('data-taken','');
// Where the script had to build other elements at this width, the island is a
// new one, and the same control stands in it.
const now=root.isConnected?root:document.querySelector('[data-island-at="'+root.getAttribute('data-island-at')+'"]')||root;
const there=at=>{
if(at.isConnected)return at;
const el=at.closest('button,a[href],input,textarea,select,summary,[role]')||at;
const same=e=>e.getAttribute('aria-label')===el.getAttribute('aria-label')&&e.textContent===el.textContent;
const i=[...el.getRootNode().querySelectorAll(el.localName)].filter(same).indexOf(el);
return [...now.querySelectorAll(el.localName)].filter(same)[i]};
for(let i=0;i<kept.length;){
const[type,was,value,own]=kept[i];
if(own!==root){i++;continue}
kept.splice(i,1);
const at=there(was);
if(!at)continue;
if(type==='click'){
// An opener already opened its menu; a menu item closes it and still has to act.
if(at.closest('a[href],input,textarea,[popovertarget]:not([popovertargetaction=hide])'))continue;
// An icon has no click of its own; the button around it does.
let el=at;while(!el.click)el=el.parentNode;
el.click()}
else if(type==='keydown')at.dispatchEvent(new KeyboardEvent(type,{key:'Enter',bubbles:true,cancelable:true}));
else{
// A text field still holds what was typed, and writing it would move the caret.
if(at!==was||!at.matches('textarea,input:not([type=range])'))at.value=value;
at.dispatchEvent(new Event(type,{bubbles:true}))}
}};
give.touched=()=>[...touched];
return give})();''';
