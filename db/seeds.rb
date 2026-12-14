# Sample data: library members (the API has no endpoint to add them) and a
# few books. Idempotent: running it again changes nothing. `docker compose up`
# seeds the database when it creates it (bin/rails db:prepare).

[
  { card_number: "000001", name: "Anna Kowalska", email: "anna.kowalska@example.com" },
  { card_number: "000002", name: "Jan Nowak", email: "jan.nowak@example.com" },
  { card_number: "000003", name: "Maria Wiśniewska", email: "maria.wisniewska@example.com" }
].each do |attributes|
  User.find_or_create_by!(card_number: attributes[:card_number]) { |user| user.assign_attributes(attributes) }
end

[
  { serial_number: "000001", title: "Solaris", author: "Stanisław Lem" },
  { serial_number: "000002", title: "Lalka", author: "Bolesław Prus" },
  { serial_number: "000003", title: "Ferdydurke", author: "Witold Gombrowicz" },
  { serial_number: "000004", title: "Pan Tadeusz", author: "Adam Mickiewicz" },
  { serial_number: "000005", title: "Quo vadis", author: "Henryk Sienkiewicz" }
].each do |attributes|
  Book.find_or_create_by!(serial_number: attributes[:serial_number]) { |book| book.assign_attributes(attributes) }
end
