# frozen_string_literal: true

# front matter에 title_only: true가 있는 글은 첫 화면 글 목록에 제목만 싣는다.
# 글 페이지를 만들지 않으므로 최근 글, 태그, 검색, sitemap에도 나오지 않는다. 다시 공개하려면 그 줄을 지운다.
Jekyll::Hooks.register :site, :post_read do |site|
  hidden, shown = site.posts.docs.partition { |post| post.data['title_only'] }
  site.posts.docs.replace(shown)
  site.data['title_only'] = hidden.map do |post|
    { 'title' => post.data['title'], 'categories' => post.data['categories'], 'group' => post.data['group'], 'path' => post.relative_path }
  end
  # 작성 예정 글(_data/planned.yml)도 제목만 싣는다. 소분류 안에서 다른 글 뒤에 적은 순서대로 나온다.
  (site.data['planned'] || {}).each do |category, subs|
    known = (site.data['categories'].find { |c| c['name'] == category } || {})['sub'] || []
    subs.each do |sub, titles|
      raise "planned.yml: categories.yml에 없는 분류다: #{category} > #{sub}" unless known.include?(sub)

      # "- 묶음 이름: [제목, ...]"으로 적은 항목은 그 묶음 아래에 나온다.
      rows = titles.flat_map { |t| t.is_a?(Hash) ? t.flat_map { |g, ts| ts.map { |x| [x, g] } } : [[t, nil]] }
      rows.each_with_index do |(title, group), i|
        site.data['title_only'] << { 'title' => title, 'categories' => [category, sub], 'group' => group, 'path' => format('~planned-%03d', i) }
      end
    end
  end
end
