// The list of JSON the game is made of. read(path) is fetch in the browser and fs in the tests.
export async function loadData(read) {
  const [characters, enemies, objects, map, order] = await Promise.all(
    ['characters', 'enemies', 'objects', 'map', 'stages/index'].map(n => read(`data/${n}.json`)));
  const stages = {};
  for (const id of order) stages[id] = await read(`data/stages/${id}.json`);
  return { characters, enemies, objects, map, order, stages };
}
