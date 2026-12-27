---
title: House rules
order: 1
---

1. The radiator belongs to whoever is on it.
2. A closed door is a question.
3. Dinner is at six. At half past five it is late.

## The bowl

The bowl is empty when you can see the bottom:

```js
const empty = bowl.some((spot) => spot.food === 0);
if (empty) meow({ times: 12, room: 'bedroom' });
```
