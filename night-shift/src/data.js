// The list of JSON the game is made of. read(path) is fetch in the browser and fs in the tests.
export async function loadData(read) {
  const [characters, enemies, items, world, order] = await Promise.all(
    ['characters', 'enemies', 'items', 'world', 'areas/index'].map(n => read(`data/${n}.json`)));
  const areas = {};
  for (const id of order) areas[id] = await read(`data/areas/${id}.json`);
  return { characters, enemies, items, world, areas };
}
