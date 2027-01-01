# frozen_string_literal: true

# 글마다 page.related를 만든다. 본문의 post_url 링크를 양방향으로 모으고,
# 모자라면 태그가 둘 이상 겹치는 글로 채운다. _includes/related-posts.html이 읽는다.
module RelatedPosts
  LIMIT = 6
  FILL = 3
  LINK = /\{%-?\s*post_url\s+(\S+)\s*-?%\}/

  # items: { 글 이름 => { text:, tags: } }  →  { 글 이름 => [관련 글 이름, ...] }
  def self.build(items)
    out = items.to_h { |key, item| [key, item[:text].scan(LINK).flatten.uniq.select { |k| k != key && items.key?(k) }] }
    items.to_h do |key, item|
      linked = out[key] | items.keys.select { |k| out[k].include?(key) }
      shared = (items.keys - linked - [key]).map { |k| [k, (items[k][:tags] & item[:tags]).size] }
      extra = shared.select { |_, n| n >= 2 }.sort_by { |k, n| [-n, k] }.map(&:first)
      [key, (linked + extra.first([FILL - linked.size, 0].max)).first(LIMIT)]
    end
  end

  class Generator < Jekyll::Generator
    priority :low

    def generate(site)
      posts = site.posts.docs.to_h { |post| [post.basename_without_ext, post] }
      items = posts.transform_values { |post| { text: post.content, tags: post.data['tags'] || [] } }
      RelatedPosts.build(items).each do |key, names|
        posts[key].data['related'] = names.map do |name|
          post = posts[name]
          { 'url' => post.url, 'title' => post.data['title'], 'description' => post.data['description'].to_s }
        end
      end
    end
  end
end
