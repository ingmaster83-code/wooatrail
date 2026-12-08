# frozen_string_literal: true
# 우아둘레길 시군구 · 시군구×종류 페이지 설정
require 'json'
require_relative 'hub_common'

module WooaHubSite
  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      items = load(site, 'trails').map { |t| trail(t) } +
              load(site, 'mountains').map { |m| spot(m, "/mountain/#{m['slug']}/", '산·오름') } +
              load(site, 'nature_spots').map { |n| spot(n, "/nature/#{n['slug']}/", n['kindLabel'].to_s.sub('(수질검사)', '')) }
      return if items.empty?

      builder = WooaHub::Builder.new(site, items, conf)
      n = builder.build
      WooaHub.link_regions(site, items, builder, 'doNm')
      Jekyll.logger.info 'HubGenerator:', "시군구·종류 페이지 #{n}개"
    end

    private

    def load(site, name)
      file = File.join(site.source, "_rawdata/#{name}.json")
      File.exist?(file) ? JSON.parse(File.read(file, encoding: 'utf-8')).reject { |r| r['slug'].to_s.empty? } : []
    end

    def base(row, name, url, cat)
      { name: name, url: url, sido: row['doNm'].to_s, sido_slug: row['doNm'].to_s, city: row['sigunguNm'].to_s,
        cat: cat, cat_slug: WooaHub.slugify(cat), raw: row }
    end

    def trail(t)
      extra = []
      extra << "#{t['distanceKm']}km" if t['distanceKm'].to_f.positive?
      extra << t['duration'].to_s unless t['duration'].to_s.empty?
      extra << t['intro'].to_s[0, 60] unless t['intro'].to_s.empty?
      base(t, t['name'], "/trail/#{t['slug']}/", '둘레길').merge(
        addr: t['startAddr'], phone: t['managerTel'], lat: nil, lng: nil, extra: extra.join(' · '))
    end

    def spot(row, url, cat)
      text = row['overview'].to_s.gsub(/<[^>]+>/, ' ').gsub(/\s+/, ' ').strip
      base(row, row['name'], url, cat).merge(
        addr: row['address'], phone: row['phone'], lat: row['latitude'], lng: row['longitude'],
        extra: text.empty? ? '' : "#{text[0, 80]}…")
    end

    def conf
      {
        noun: '둘레길·자연명소',
        cat_label: '종류',
        source: '공공데이터(둘레길·산·자연명소·약수터) 기준입니다. 탐방로 통제, 수질, 개방 시간은 방문 전에 관리 기관 안내를 확인하세요.',
        stats: method(:stats),
        sigungu_faq: method(:sigungu_faq),
        combo_faq: method(:combo_faq)
      }
    end

    def stats(list)
      lines = []
      trails = list.select { |i| i[:raw]['distanceKm'].to_f.positive? }
      if trails.size >= 2
        total = trails.sum { |i| i[:raw]['distanceKm'].to_f }
        long = trails.max_by { |i| i[:raw]['distanceKm'].to_f }
        short = trails.min_by { |i| i[:raw]['distanceKm'].to_f }
        lines << "둘레길 #{trails.size}개 구간의 길이 합계: 약 #{total.round(1)}km"
        lines << "가장 긴 길: #{long[:name]} (#{long[:raw]['distanceKm']}km)"
        lines << "가장 짧은 길: #{short[:name]} (#{short[:raw]['distanceKm']}km)"
      end
      parking = list.count { |i| !i[:raw]['parking'].to_s.empty? }
      lines << "주차 안내가 등록된 곳: #{parking}곳" if parking.positive?
      return '' if lines.empty?

      %(<ul class="hub-facts">#{lines.map { |l| "<li>#{WooaHub.h(l)}</li>" }.join}</ul>)
    end

    def sigungu_faq(_sido, city, list, cats)
      [
        ["#{city}에서 걸을 만한 곳은 몇 곳인가요?", "이 사이트에 등록된 곳은 #{list.size}곳입니다. #{cats.map { |c, n| "#{c} #{n}곳" }.join(', ')}입니다."],
        ['가기 전에 무엇을 확인해야 하나요?', '산불 조심 기간의 탐방로 통제, 날씨, 일몰 시각, 약수터의 최신 수질검사 결과를 확인하세요.'],
        ['산에서 사고가 나면?', '119에 신고하고 등산로의 위치 표지판 번호를 알려주면 위치 파악에 도움이 됩니다.']
      ]
    end

    def combo_faq(_sido, city, cat, list, near)
      names = list.first(5).map { |i| i[:name] }.join(', ')
      faq = [["#{city}의 #{WooaHub.josa(cat, '은', '는')} 몇 곳인가요?", "#{list.size}곳이 등록돼 있습니다. #{names}#{list.size > 5 ? ' 등' : ''}입니다."]]
      unless near.empty?
        d, i = near.first
        faq << ["#{city} 밖에서 가까운 곳은 어디인가요?", "#{i[:sido]} #{i[:city]}의 #{i[:name]}이(가) #{city} 중심에서 직선거리 약 #{d.round(1)}km입니다."]
      end
      faq << ['가기 전에 무엇을 확인해야 하나요?', '통제 여부, 날씨, 개방 시간을 확인하세요.']
    end
  end
end
