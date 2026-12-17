module Opini
  class DiscoveryController < ApplicationController
    KINDS = (ArticleKinds::KINDS - ["fakta"]).freeze
    ORDERS = %w[terbaru pilihan].freeze

    before_action :set_following_cache_control, only: :following
    before_action :require_editorial_home
    before_action :authenticate_user!, only: :following

    def following
      load_page(FollowingFeed.articles_for(current_user, scope: public_articles))
    end

    def stories
      return not_found unless ArticleKinds.enabled?

      @kinds = KINDS
      @kind = params[:kind].presence_in(KINDS)
      @orders = ORDERS
      @order = params[:filter].presence_in(ORDERS) || ORDERS.first
      scope = public_articles.where(opini_kind: @kind || KINDS)
      scope = scope.featured if @order == "pilihan"
      load_page(scope)
    end

    def topics
      @topics = curated_tags.filter_map do |tag|
        latest = articles_for(tag).maximum(:published_at)
        [tag, latest] if latest
      end
    end

    def topic
      @tag = curated_tags.detect { |tag| tag.name == params[:slug] }
      return not_found unless @tag

      scope = articles_for(@tag)
      @latest = scope.maximum(:published_at)
      load_page(scope)
    end

    private

    def set_following_cache_control
      unset_cache_control_headers
      no_store
    end

    def require_editorial_home
      not_found unless Home.enabled?
    end

    def curated_tags
      Home::Queries.tags_by_slugs(Settings::Opini.liputan_tags.first(Config::TAG_LIST_LIMITS.fetch("liputan_tags")))
    end

    def public_articles
      ArticleKinds.public_articles.from_subforem
    end

    def articles_for(tag)
      public_articles.cached_tagged_with(tag.name)
    end

    def load_page(scope)
      @page = Home.normalize_page(params[:page].to_s)
      ids = scope.reorder(published_at: :desc, id: :desc).offset((@page - 1) * Home::PER_PAGE)
        .limit(Home::PER_PAGE + 1).ids
      @story_ids = ids.first(Home::PER_PAGE)
      @has_next = @page < Home::MAX_PAGE && ids.size > Home::PER_PAGE
    end
  end
end
