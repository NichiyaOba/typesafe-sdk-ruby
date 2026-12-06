# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TypeSafe::SystemOne::APIError do
  def message_for(body, status: 400)
    described_class.new(status: status, body: body).message
  end

  it 'extracts the message in the SDK priority order' do
    expect(message_for({ 'error' => 'a', 'message' => 'b' })).to eq('400 a')
    expect(message_for({ 'error' => { 'message' => 'nested' } })).to eq('400 nested')
    expect(message_for({ 'message' => 'm' })).to eq('400 m')
    expect(message_for({ 'detail' => 'd' })).to eq('400 d')
    expect(message_for({ 'detail' => { 'message' => 'dm' } })).to eq('400 dm')
  end

  it 'joins validation details with their location' do
    body = { 'detail' => [{ 'loc' => %w[body questions q], 'msg' => 'bad' }, { 'msg' => 'worse' }] }
    expect(message_for(body)).to eq('400 questions.q: bad; worse')
  end

  it 'truncates extracted messages to 200 characters' do
    expect(message_for({ 'message' => 'x' * 500 })).to eq("400 #{'x' * 200}…")
  end

  it 'does not put bodies it cannot read into the message' do
    expect(message_for(nil)).to eq('400 status code (no body)')
    expect(message_for('echoed SECRET')).to eq('400 status code (unrecognized body)')
    expect(message_for({ 'error' => { 'input' => 'SECRET' } })).to eq('400 status code (unrecognized body)')
  end
end
