FROM ruby:4.0.10-slim AS base
WORKDIR /rails

# Build stage: a compiler is needed only to build native gem extensions.
FROM base AS build
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential && \
    rm -rf /var/lib/apt/lists/*
COPY Gemfile Gemfile.lock ./
RUN bundle install

# Final image: Ruby, installed gems and the app, without the build toolchain.
FROM base
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY . .

EXPOSE 3000
CMD ["bin/rails", "server", "-b", "0.0.0.0"]
