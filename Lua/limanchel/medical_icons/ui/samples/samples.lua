local samples = {}

function samples.choose(item_names, count, random_index)
   assert(type(count) == "number" and count >= 0 and count % 1 == 0, "неверный размер выборки")
   assert(type(random_index) == "function", "нужен генератор индекса")
   local pool, result = {}, {}
   for index, name in ipairs(item_names) do
      pool[index] = name
   end
   for index = 1, math.min(count, #pool) do
      local chosen = random_index(index, #pool)
      assert(
         type(chosen) == "number" and chosen % 1 == 0 and chosen >= index and chosen <= #pool,
         "генератор вернул неверный индекс"
      )
      pool[index], pool[chosen] = pool[chosen], pool[index]
      result[index] = pool[index]
   end
   return result
end

return samples
