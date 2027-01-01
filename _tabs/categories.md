---
title: 카테고리
icon: fas fa-stream
order: 1
---

링크가 있는 제목은 게시한 글, 회색 제목은 준비 중인 글이다. 숫자는 게시한 글 / 전체 글 수.

{% assign all = site.posts | concat: site.data.title_only %}{% for c in site.data.categories %}{% assign group = all | where_exp: "p", "p.categories[0] == c.name" %}{% assign posted = site.posts | where_exp: "p", "p.categories[0] == c.name" %}{% if group.size > 0 %}
<h2 class="cat-top">{{ c.name }} <span class="cat-count">{{ posted.size }} / {{ group.size }}</span></h2>
{% for s in c.sub %}{% assign items = group | where_exp: "p", "p.categories[1] == s" | sort: "path" %}{% if items.size > 0 %}
<h3 class="cat-sub">{{ s }}</h3>
<ul class="cat-list">
{% assign plain = items | where_exp: "p", "p.group == nil" %}{% for p in plain %}<li>{% if p.url %}<a href="{{ p.url | relative_url }}">{{ p.title }}</a>{% else %}<span class="title-only">{{ p.title }}</span>{% endif %}</li>
{% endfor %}{% for g in c.group %}{% assign grouped = items | where: "group", g %}{% if grouped.size > 0 %}<li class="cat-group"><span>{{ g }}</span><ul>
{% for p in grouped %}<li>{% if p.url %}<a href="{{ p.url | relative_url }}">{{ p.title }}</a>{% else %}<span class="title-only">{{ p.title }}</span>{% endif %}</li>
{% endfor %}</ul></li>
{% endif %}{% endfor %}</ul>
{% endif %}{% endfor %}{% endif %}{% endfor %}
