// Rebuild with node design-archive/difficulty/waters_cards.cjs after the catalog test.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const all=require('../../build/waters-check/analysis.json')
const grids=[...require('./sandy-01.json').cases,...require('./waters-01.json').cases]
assert.equal(all.length,250)
const data=all.map((b,i)=>{
 assert.equal(b.grid,grids[i].grid)
 assert.equal(b.number,i+1)
 const prev=all[i-1],next=all[i+1],start=i%50===0,end=i%50===49
 if(i>=50&&b.tier===4)assert(next.lines<=18 && next.tier<=2)
 if(i>=50&&b.lines>=25)assert(next.lines<25)
 const why=[]
 if(start)why.push(i?'Вход в бухту с короткого поля первой ступени.':'Первая самостоятельная задача после обучения.')
 if(end)why.push('Финал бухты. В расчёте после прямых выводов остаётся не более десяти линий.')
 if(!start&&prev.tier===4)why.push('Передышка после задачи на связность. Ограничили длину и снизили требуемую ступень.')
 if(!start&&prev.lines-b.lines>=5)why.push('Поле короче предыдущего на '+(prev.lines-b.lines)+' линий.')
 if(!end&&b.lines-next.lines>=5)why.push('За этой задачей следует более короткое поле.')
 if(b.tier===4)why.push('Здесь проверяем работу с группами. Затем возвращаемся к локальному подсчёту.')
 if(b.lines>=25)why.push('Длинное поле. Остаток ограничен десятью линиями.')
 if(b.lines<=12&&b.tier===3)why.push('Компактная задача с риском отделить часть медуз.')
 if(!why.length)why.push(['','Закрепление прямых выводов без дополнительных приёмов.','Задача на подсчёт свободных щупалец с обеих сторон.','Задача на исключение замкнутых сочетаний.'][b.tier])
 const extra={1:'Дерево без удвоений, есть тройка.',2:'Четвёрка с двумя соседками без единиц среди них.',3:'Тройка с двумя соседками без единиц среди них. Нет четвёрок и пятёрок, троек не больше трёх.',4:'Подсчёт у тройки рядом с единицей, у которой есть выбор направлений.',5:'Пара единиц, у каждой два направления.',7:'Одна пара пересекающихся путей, применяется запрет пересечения.',8:'Пара двоек, у каждой два направления.',13:'Есть пятёрка.',16:'Есть шестёрка.',50:'Пересечение и остаток от пяти до девяти линий.'}
 if([12,24,39].includes(b.number))extra[b.number]='Решатель применяет запрет пересечения.'
 if([18,28,36,48].includes(b.number))extra[b.number]='После прямых выводов остаётся минимум шесть линий.'
 if(extra[b.number])why.push(extra[b.number])
 return [b.islands,b.lines,b.tier,b.openingLines,b.peakRuns,b.rules,why]
})
const html=`<!doctype html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Знакомые воды · Разбор уровня</title>
<style>
*{box-sizing:border-box}body{font:17px/1.55 system-ui,sans-serif;color:#123f45;background:#edf7f4;margin:0}main{max-width:720px;margin:auto;padding:clamp(16px,4vw,40px)}h1,h2{line-height:1.2}h1{font-size:clamp(26px,6vw,40px)}small,footer{font-size:14px;color:#416a70}article{background:white;border-radius:22px;padding:12px 24px;margin:24px 0;box-shadow:0 6px 24px #16473d0c}label,input,button{font:inherit}form{display:flex;align-items:center;flex-wrap:wrap;gap:10px}input,button{padding:10px;border-radius:12px;border:1px solid #86b3ac}button{background:#12665e;color:white;padding-inline:18px;cursor:pointer}summary{cursor:pointer;font-weight:650;color:#11665d}details{border-top:1px solid #d3e7e2;padding:15px 0}ul{padding-left:20px}a{color:#11665d}#notice{font-size:15px}footer{padding-top:20px}</style>
<main><small>JELLYFISH FRIENDS　/　ЗНАКОМЫЕ ВОДЫ　/　01</small>
<h1>Почему здесь это поле?</h1>
<p id="notice">Открывай карточку после прохождения. Остальные поля останутся скрыты. Расстановок и личных оценок здесь нет.</p>
<form><label for="n">Уровень</label><input id="n" type="number" min="1" max="250" required placeholder="1–250"><button>Показать</button></form>
<section id="card" aria-live="polite"></section>
<footer>Ступень показывает, какого набора приёмов хватило решателю. Впечатление игрока может отличаться. Остаток включает простые ходы, которые станут доступны позднее.<br><a href="waters-01.md">Методика отбора</a> · <a href="../index.html">Дизайн-архив</a></footer></main>
<script>
const data=${JSON.stringify(data)}
const bays=['Песчаная бухта','Стеклянное мелководье','Коралловый сад','Шёлковый фьорд','Янтарный лес']
const rules=['','Единственное направление','Максимальная вместимость','Обязательная часть связи','Точный остаток у соседки','Заполненная медуза','Запрет пересечения','Исключение изолированной пары','Выход из группы трёх','Ограничение у цепочки 2–3–2','Свободный конец у группы','Выход из объединения двух групп','Единственный путь между частями','Запрет отрезать часть поля пересечением']
const input=document.querySelector('input'),card=document.querySelector('#card')
function show(){
 const n=Number(location.hash.slice(1))
 card.innerHTML=''
 if(!Number.isInteger(n)||n<1||n>250)return
 input.value=n
 const [size,lines,tier,opening,runs,ids,why]=data[n-1]
 card.innerHTML='<article><h2>№ '+n+' · '+bays[Math.floor((n-1)/50)]+'</h2><small>Место в бухте '+((n-1)%50+1)+' из 50 · Десятка '+(Math.floor((n-1)%50/10)+1)+'</small><p>Медуз <b>'+size+'</b> · Линий <b>'+lines+'</b> · Ступень <b>'+tier+'</b></p><ul>'+why.map(w=>'<li>'+w+'</li>').join('')+'</ul><details><summary>Что обнаружил решатель</summary><p>Прямыми выводами до первой остановки установлено '+opening+' из '+lines+' линий. Остаток — '+(lines-opening)+'. Серий выводов на наивысшей ступени — '+runs+'.</p><p>Приёмы в порядке первого применения в одном разборе</p><ul>'+ids.map(id=>'<li>'+id+'. '+rules[id]+'</li>').join('')+'</ul></details></article>'
}
document.querySelector('form').onsubmit=e=>{e.preventDefault();location.hash=input.value;show()}
window.onhashchange=show
show()
</script></html>`
fs.writeFileSync(path.join(__dirname,'waters-cards.html'),html)
