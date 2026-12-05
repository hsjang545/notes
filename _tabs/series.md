---
# 파트별 글을 읽는 순서대로 보여 준다. 글의 front matter에 series와 series_order가 있어야 나온다.
title: 시리즈
icon: fas fa-list-ol
order: 1
---

파트별로 읽는 순서대로 모았습니다. 글이 게시되면 해당 파트가 여기에 나타납니다.

{% assign parts = site.data.series %}
{% for part in parts %}
{% assign items = site.posts | where: "series", part.key | sort: "series_order" %}
{% if items.size > 0 %}
## {{ part.title }}

{{ part.summary }}

{% for p in items %}
{{ forloop.index }}. [{{ p.title }}]({{ p.url | relative_url }})
{% endfor %}
{% endif %}
{% endfor %}
