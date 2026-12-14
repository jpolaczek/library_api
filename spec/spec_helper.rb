RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  # Stubbing a method that does not exist on the real object fails the spec.
  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.disable_monkey_patching!

  # Run specs in random order to surface order dependencies.
  # Reproduce a given order with `--seed <number>`.
  config.order = :random
  Kernel.srand config.seed
end
