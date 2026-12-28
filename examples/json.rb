# frozen_string_literal: true

require "json"

# JSON is a package of Spinel with C code of its own.
order = JSON.parse('{"table": 7, "dishes": [{"name": "ラーメン", "price": 900}, {"name": "餃子", "price": 450}]}')
total = order["dishes"].sum { |dish| dish["price"].to_i }
puts JSON.generate({ "table" => order["table"], "total" => total })
begin
  JSON.parse('{"table": ')
rescue JSON::ParserError
  puts "not JSON"
end
