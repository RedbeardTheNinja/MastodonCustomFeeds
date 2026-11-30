# frozen_string_literal: true

namespace :mastodon_custom_feeds do
  namespace :dev do
    desc <<~DESC
      Seed example custom feeds for development and screenshots. Safe to run multiple times.

      Creates three feeds for the admin account:
        1. New To Me          — followed_posts source, interacted_posts filter, on_interaction removal
        2. Remote: #mastodon  — remote_tag_timeline pull source (fosstodon.org)
        3. Remote: fosstodon  — remote_public_timeline pull source (fosstodon.org)

      The New To Me feed has sample posts pushed into Redis for preview.
      Remote feeds are configured but empty (run the pull worker to fetch real posts).

      Usage:
        bin/rails mastodon_custom_feeds:dev:seed
    DESC
    task seed: :environment do
      admin_user = User.find_by(email: 'admin@localhost') || User.admins.first
      abort 'No admin user found. Run bin/setup first.' unless admin_user

      admin_account = admin_user.account
      # Keep the session alive so signed_in_recently? guards pass in workers
      admin_user.update!(current_sign_in_at: Time.now.utc)

      cf_manager = CustomFeeds::FeedManager.instance

      Chewy.strategy(:mastodon) do
        # -----------------------------------------------------------------------
        # 1. New To Me feed
        #    Source: followed accounts (home feed delivery path)
        #    Filter: hide posts already interacted with
        #    Removal: remove on favourite / boost / reply
        #    Overflow: drop oldest posts first
        # -----------------------------------------------------------------------

        ntm_poster = Account.create_with(
          username:     'ntm_demo_poster',
          display_name: 'New To Me Demo',
          note:         'Demo account whose posts feed the New To Me example.'
        ).find_or_create_by!(id: 11_000_000)

        ntm_poster_user = User.create_with(
          account_id:                   ntm_poster.id,
          agreement:                    true,
          password:                     SecureRandom.hex,
          email:                        ENV.fetch('CF_NTM_EMAIL', 'ntm_demo_poster@localhost'),
          confirmed_at:                 Time.now.utc,
          approved:                     true,
          bypass_registration_checks:   true
        ).find_or_create_by!(id: 11_000_000)
        ntm_poster_user.mark_email_as_confirmed!
        ntm_poster_user.approve!

        Follow.find_or_create_by!(account: admin_account, target_account: ntm_poster)

        ntm_list = List.create_with(title: 'New To Me')
                       .find_or_create_by!(account: admin_account, title: 'New To Me')

        ntm_config = CustomFeedConfig.find_or_create_by!(list: ntm_list, account: admin_account) do |c|
          c.enabled = true
        end

        [
          { phase: 'source',            step_type: 'followed_posts',   position: 0, options: {} },
          { phase: 'filter',            step_type: 'interacted_posts', position: 0, options: {} },
          { phase: 'removal_strategy',  step_type: 'on_interaction',   position: 0, options: {} },
          { phase: 'overflow_strategy', step_type: 'oldest_first',     position: 0, options: {} },
        ].each do |attrs|
          CustomFeedStep.find_or_create_by!(
            custom_feed_config: ntm_config,
            phase:              attrs[:phase],
            step_type:          attrs[:step_type]
          ) { |s| s.position = attrs[:position]; s.options = attrs[:options] }
        end

        ListAccount.find_or_create_by!(list: ntm_list, account: ntm_poster)

        posts = [
          Status.create_with(
            text:       'This is a plain text post that will appear in your New To Me feed. ' \
                        'Try liking it — it should disappear!',
            account:    ntm_poster,
            visibility: :public
          ).find_or_create_by!(id: 11_000_000),

          Status.create_with(
            text:       'This post has hashtags. #NewToMe #Mastodon #FediDev',
            account:    ntm_poster,
            visibility: :public
          ).find_or_create_by!(id: 11_000_001),

          Status.create_with(
            text:        'The content behind this CW is perfectly safe.',
            spoiler_text: 'New To Me feed test — click to expand',
            account:     ntm_poster,
            visibility:  :public
          ).find_or_create_by!(id: 11_000_002),

          Status.create_with(
            text:       'Unlisted post — still eligible for New To Me.',
            account:    ntm_poster,
            visibility: :unlisted
          ).find_or_create_by!(id: 11_000_003),

          Status.create_with(
            text:       'Another demo post. The New To Me feed works with any number of posts in the queue.',
            account:    ntm_poster,
            visibility: :public
          ).find_or_create_by!(id: 11_000_004),
        ]

        posts.select { |s| s.text.include?('#') }.each { |s| ProcessHashtagsService.new.call(s) }
        posts.each { |s| cf_manager.push(ntm_config, s) }

        ntm_size = RedisConnection.with { |r| r.zcard(cf_manager.key(ntm_list.id)) }
        puts "\n=== New To Me feed ==="
        puts "  List   ##{ntm_list.id}   '#{ntm_list.title}'"
        puts "  Config ##{ntm_config.id}"
        puts "  Feed   #{ntm_size} posts in Redis"
        puts "  URL    http://localhost:3000/web/lists/#{ntm_list.id}"

        # -----------------------------------------------------------------------
        # 2. Remote tag feed
        #    Pull source: #mastodon tag from fosstodon.org, refreshed every 15 min
        # -----------------------------------------------------------------------

        tag_list = List.create_with(title: 'Remote: #mastodon')
                       .find_or_create_by!(account: admin_account, title: 'Remote: #mastodon')

        tag_config = CustomFeedConfig.find_or_create_by!(list: tag_list, account: admin_account) do |c|
          c.enabled              = true
          c.pull_cadence_minutes = 15
        end

        CustomFeedStep.find_or_create_by!(
          custom_feed_config: tag_config,
          phase:              'source',
          step_type:          'remote_tag_timeline'
        ) do |s|
          s.position = 0
          s.options  = { 'tags' => ['mastodon'], 'domains' => ['fosstodon.org'], 'limit_per_run' => 40 }
        end

        puts "\n=== Remote tag feed ==="
        puts "  List   ##{tag_list.id}   '#{tag_list.title}'"
        puts "  Config ##{tag_config.id}"
        puts "  Note   Pull source — run the pull worker to populate"

        # -----------------------------------------------------------------------
        # 3. Remote public feed
        #    Pull source: local timeline of fosstodon.org, refreshed every 30 min
        # -----------------------------------------------------------------------

        pub_list = List.create_with(title: 'Remote: fosstodon.org')
                       .find_or_create_by!(account: admin_account, title: 'Remote: fosstodon.org')

        pub_config = CustomFeedConfig.find_or_create_by!(list: pub_list, account: admin_account) do |c|
          c.enabled              = true
          c.pull_cadence_minutes = 30
        end

        CustomFeedStep.find_or_create_by!(
          custom_feed_config: pub_config,
          phase:              'source',
          step_type:          'remote_public_timeline'
        ) do |s|
          s.position = 0
          s.options  = { 'sources' => [{ 'domain' => 'fosstodon.org', 'local_only' => true }], 'limit_per_run' => 40 }
        end

        puts "\n=== Remote public feed ==="
        puts "  List   ##{pub_list.id}   '#{pub_list.title}'"
        puts "  Config ##{pub_config.id}"
        puts "  Note   Pull source — run the pull worker to populate"
      end

      puts "\nDone. Visit http://localhost:3000/web/custom_feeds"
      puts "Take screenshots: node /path/to/mastodon-custom-feeds/scripts/take_screenshots.mjs"
    end
  end
end
