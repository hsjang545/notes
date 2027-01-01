# frozen_string_literal: true
#
# Rouge의 shell lexer는 내장 명령만 구분한다. ros2, cmake처럼 줄이나 pipe의 첫 단어로 오는 명령에도 색을 준다.

require 'rouge'

module ShellCommandHighlight
  WORD = %r{[\w./~+@-]+}

  def stream_tokens(str, &block)
    tokens = []
    super(str) { |tok, val| tokens << [tok, val.dup] unless val.empty? }

    command = true   # 다음 단어가 명령인지
    assigned = false # 바로 앞이 VAR= 인지
    tokens.each_with_index do |(tok, val), i|
      following = tokens[i + 1]
      # in.mcap의 in처럼 단어의 일부인 예약어는 일반 글자로 되돌린다
      if tok == Rouge::Token::Tokens::Keyword && val !~ /\s\z/ && following && following[1] =~ %r{\A[./\w-]}
        tok = Rouge::Token::Tokens::Text
      end

      if tok == Rouge::Token::Tokens::Text
        val.scan(/\n|\s+|[|;&]|[^\s|;&]+/) do |part|
          if part == "\n" || part =~ /\A[|;&]\z/
            command = true
            assigned = false
          elsif part =~ /\A\s+\z/
            command = true if assigned
            assigned = false
          elsif assigned
            # 변수에 넣는 값은 그대로 둔다
          elsif command && part =~ /\A#{WORD}\z/o
            command = false
            block.call(Rouge::Token::Tokens::Name::Function, part)
            next
          else
            command = false
          end
          block.call(Rouge::Token::Tokens::Text, part)
        end
        next
      end

      # Rouge의 token은 class라 case/when(===)으로는 비교되지 않는다
      if tok == Rouge::Token::Tokens::Keyword
        command = val !~ /\Ain\s*\z|\Afor\s*\z/
      elsif tok == Rouge::Token::Tokens::Operator && val == '='
        assigned = command
      elsif tok == Rouge::Token::Tokens::Operator || tok == Rouge::Token::Tokens::Punctuation
        command = true if val =~ /\A(&&|\|\||;|\()\z/
      elsif tok == Rouge::Token::Tokens::Name::Builtin
        command = val.strip == 'sudo'
      elsif tok != Rouge::Token::Tokens::Name::Variable && !tok.qualname.start_with?('Comment')
        command = false unless assigned
      end
      block.call(tok, val)
    end
  end
end

# RegexLexer.prepend는 lexer 규칙용으로 바뀌어 있어 Module의 prepend를 쓴다
Module.instance_method(:prepend).bind_call(Rouge::Lexers::Shell, ShellCommandHighlight)
